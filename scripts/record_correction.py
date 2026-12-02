#!/usr/bin/env python3
"""Agrega una corrección versionada sin tocar el evento ni el original."""
from __future__ import annotations

import argparse
import hashlib
import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EDITABLE_FIELDS = {
    "type", "occurred_at_utc", "raw_timestamp", "timestamp_epoch",
    "time_certainty", "validation_status", "content", "payload", "problem",
}


def json_text(value: object) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", type=Path, default=ROOT / "data/halley7.sqlite")
    parser.add_argument("--event-id", required=True)
    patch_group = parser.add_mutually_exclusive_group(required=True)
    patch_group.add_argument("--patch-json", help="JSON con campos corregidos")
    patch_group.add_argument("--patch-file", type=Path, help="Archivo UTF-8 con el objeto JSON corregido")
    parser.add_argument("--reason", required=True)
    parser.add_argument("--author", required=True)
    args = parser.parse_args()
    patch_text = args.patch_file.read_text(encoding="utf-8-sig") if args.patch_file else args.patch_json
    patch = json.loads(patch_text)
    if not isinstance(patch, dict) or not patch:
        raise ValueError("La corrección debe ser un objeto JSON no vacío")
    unknown = set(patch) - EDITABLE_FIELDS
    if unknown:
        raise ValueError(f"Campos no corregibles para conservar procedencia: {sorted(unknown)}")

    with sqlite3.connect(args.db) as conn:
        conn.execute("PRAGMA foreign_keys = ON")
        event = conn.execute(
            "SELECT original_record_id FROM normalized_event WHERE event_id=?", (args.event_id,)
        ).fetchone()
        if not event:
            raise ValueError(f"No existe el evento {args.event_id}")
        case_id = conn.execute(
            "SELECT case_id FROM forensic_case ORDER BY rowid DESC LIMIT 1"
        ).fetchone()[0]
        latest = conn.execute(
            "SELECT evidence_version_id,dataset_version FROM evidence_version WHERE case_id=? "
            "ORDER BY evidence_version_id DESC LIMIT 1", (case_id,)
        ).fetchone()
        canonical_patch = json_text(patch)
        duplicate = conn.execute(
            "SELECT c.evidence_version_id,v.dataset_version FROM correction c "
            "JOIN evidence_version v USING(evidence_version_id) "
            "WHERE c.event_id=? AND c.correction_json=? AND c.reason=? AND c.author=? "
            "ORDER BY c.correction_id DESC LIMIT 1",
            (args.event_id, canonical_patch, args.reason, args.author),
        ).fetchone()
        if duplicate:
            print(f"Corrección ya registrada: versión {duplicate[1]}")
            return 0
        if latest is None:
            raise ValueError("No hay versión base. Ejecuta primero el arranque integrado.")

        version = "sha256:" + hashlib.sha256(
            f"{latest[1]}\n{args.event_id}\n{canonical_patch}\n{args.reason}\n{args.author}".encode("utf-8")
        ).hexdigest()
        created = now()
        cur = conn.execute(
            "INSERT INTO evidence_version(case_id,parent_version_id,created_at_utc,change_summary,dataset_version) "
            "VALUES(?,?,?,?,?)",
            (case_id, latest[0], created, f"Corrección versionada de {args.event_id}: {args.reason}", version),
        )
        version_id = cur.lastrowid
        conn.execute(
            "INSERT INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) "
            "SELECT ?,evidence_type,evidence_id,evidence_view FROM version_evidence WHERE evidence_version_id=?",
            (version_id, latest[0]),
        )
        cur = conn.execute(
            "INSERT INTO correction(evidence_version_id,original_record_id,event_id,correction_json,reason,author,created_at_utc) "
            "VALUES(?,?,?,?,?,?,?)",
            (version_id, event[0], args.event_id, canonical_patch, args.reason, args.author, created),
        )
        correction_id = cur.lastrowid
        conn.execute(
            "INSERT INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) "
            "VALUES(?,?,?,?)", (version_id, "correction", str(correction_id), "corrected")
        )
        conn.execute(
            "INSERT INTO audit_log(case_id,actor,action,target_type,target_id,occurred_at_utc,details_json) "
            "VALUES(?,?,?,?,?,?,?)",
            (case_id, args.author, "append_correction", "event", args.event_id, created,
             json_text({"correction_id": correction_id, "version_id": version_id, "reason": args.reason})),
        )
        conn.commit()
    print(f"Corrección registrada: {args.event_id} | versión {version}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
