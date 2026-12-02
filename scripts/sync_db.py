#!/usr/bin/env python3
"""Guarda los originales del Anexo A y sus eventos en SQLite local."""
from __future__ import annotations

import argparse
import hashlib
import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_FILES = (
    "raw/tarjetas.csv",
    "raw/radio.txt",
    "raw/energia.json",
    "raw/presencia.csv",
    "raw/temperatura.csv",
    "raw/bitacora.txt",
    "reference/personal.csv",
    "reference/estacion.csv",
)
ALLOWED_STATUS = {"valid", "ambiguous", "rejected", "conflicting"}


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def json_text(value: object) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def status_for_db(value: object) -> str:
    status = str(value or "rejected")
    if status in ALLOWED_STATUS:
        return status
    if "ambiguous" in status:
        return "ambiguous"
    if "conflict" in status or "duplicate" in status:
        return "conflicting"
    if status == "valid":
        return "valid"
    return "rejected"


def save(case: dict, events: list[dict], data_root: Path, db_path: Path) -> tuple[int, int, int]:
    db_path.parent.mkdir(parents=True, exist_ok=True)
    now = utc_now()
    with sqlite3.connect(db_path) as conn:
        conn.execute("PRAGMA foreign_keys = ON")
        conn.execute(
            "INSERT INTO forensic_case(case_id,title) VALUES(?,?) "
            "ON CONFLICT(case_id) DO NOTHING",
            (case["case_id"], "Halley-7: lo que pasó durante la tormenta"),
        )
        version = case["dataset_version"]
        row = conn.execute(
            "SELECT evidence_version_id FROM evidence_version WHERE case_id=? AND dataset_version=? "
            "ORDER BY evidence_version_id DESC LIMIT 1",
            (case["case_id"], version),
        ).fetchone()
        if row:
            version_id = row[0]
        else:
            parent = conn.execute(
                "SELECT evidence_version_id FROM evidence_version WHERE case_id=? "
                "ORDER BY evidence_version_id DESC LIMIT 1", (case["case_id"],)
            ).fetchone()
            cur = conn.execute(
                "INSERT INTO evidence_version(case_id,parent_version_id,created_at_utc,change_summary,dataset_version) "
                "VALUES(?,?,?,?,?)",
                (case["case_id"], parent[0] if parent else None, now, "Snapshot importado desde los ocho archivos del Anexo A", version),
            )
            version_id = cur.lastrowid

        source_ids: dict[str, int] = {}
        original_ids: dict[str, int] = {}
        inserted_sources = 0
        for relative in SOURCE_FILES:
            path = data_root / relative
            if not path.is_file():
                raise FileNotFoundError(f"Falta una fuente requerida por el PDF: {path}")
            raw_bytes = path.read_bytes()
            file_name = path.name
            digest = hashlib.sha256(raw_bytes).hexdigest()
            row = conn.execute(
                "SELECT source_id FROM source_file WHERE case_id=? AND file_name=? AND content_sha256=? "
                "ORDER BY source_id DESC LIMIT 1", (case["case_id"], file_name, digest)
            ).fetchone()
            if row:
                source_id = row[0]
            else:
                cur = conn.execute(
                    "INSERT INTO source_file(case_id,file_name,format,content_sha256,time_standard,ingested_at_utc) "
                    "VALUES(?,?,?,?,?,?)",
                    (case["case_id"], file_name, path.suffix.lower(), digest, "UTC", now),
                )
                source_id = cur.lastrowid
                raw_text = raw_bytes.decode("utf-8", errors="strict")
                conn.execute(
                    "INSERT INTO original_record(source_id,record_ordinal,raw_content,sha256,received_at_utc,metadata_json) "
                    "VALUES(?,?,?,?,?,?)",
                    (source_id, 1, raw_text, digest, now, json_text({"scope": "archivo original completo", "bytes": len(raw_bytes)})),
                )
                inserted_sources += 1
            original = conn.execute(
                "SELECT original_record_id FROM original_record WHERE source_id=? AND record_ordinal=1", (source_id,)
            ).fetchone()
            source_ids[file_name] = source_id
            original_ids[file_name] = original[0]
            conn.execute(
                "INSERT OR IGNORE INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) "
                "VALUES(?,?,?,?)", (version_id, "source", str(source_id), "original")
            )
            conn.execute(
                "INSERT OR IGNORE INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) "
                "VALUES(?,?,?,?)", (version_id, "original_record", str(original[0]), "original")
            )

        inserted_events = 0
        inserted_anomalies = 0
        for event in events:
            event_id = str(event.get("event_id") or event.get("id") or "")
            if not event_id:
                raise ValueError("Evento normalizado sin event_id/id")
            source_name = str(event.get("source_id") or event.get("provenance", {}).get("file") or "")
            original_id = original_ids.get(source_name)
            if original_id is None:
                raise ValueError(f"Evento {event_id} no referencia uno de los ocho archivos: {source_name}")
            stable_event = dict(event)
            stable_event.pop("ingested_at_utc", None)
            serialized = json_text(stable_event)
            existing = conn.execute(
                "SELECT payload_json FROM normalized_event WHERE event_id=?", (event_id,)
            ).fetchone()
            if existing:
                if existing[0] != serialized:
                    raise ValueError(
                        f"El ID {event_id} ya existe con otro contenido. El original no se sobrescribió; "
                        "cree una corrección versionada."
                    )
                continue
            status = status_for_db(event.get("validation_status"))
            conn.execute(
                "INSERT INTO normalized_event(event_id,original_record_id,event_type,occurred_at_utc,raw_timestamp,"
                "time_certainty,payload_json,validation_status,created_at_utc) VALUES(?,?,?,?,?,?,?,?,?)",
                (
                    event_id, original_id, str(event.get("type") or event.get("event_type") or "unknown"),
                    event.get("occurred_at_utc"), event.get("raw_timestamp"),
                    str(event.get("time_certainty") or "unresolved"), serialized, status, now,
                ),
            )
            inserted_events += 1
            conn.execute(
                "INSERT OR IGNORE INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) "
                "VALUES(?,?,?,?)", (version_id, "event", event_id, "original")
            )
            diagnostics = event.get("diagnostics") or []
            if event.get("problem") and not diagnostics:
                diagnostics = [{"code": status.upper(), "message": event["problem"]}]
            if status != "valid" and not diagnostics:
                diagnostics = [{"code": status.upper(), "message": "Registro conservado con estado no válido."}]
            for diagnostic in diagnostics:
                code = str(diagnostic.get("code") or status.upper())
                description = str(diagnostic.get("message") or diagnostic.get("description") or code)
                severity = "error" if status == "rejected" else "warning"
                cur = conn.execute(
                    "INSERT INTO anomaly(original_record_id,event_id,code,severity,description,details_json,created_at_utc) "
                    "VALUES(?,?,?,?,?,?,?)",
                    (original_id, event_id, code, severity, description, json_text(diagnostic), now),
                )
                anomaly_id = cur.lastrowid
                inserted_anomalies += 1
                conn.execute(
                    "INSERT OR IGNORE INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) "
                    "VALUES(?,?,?,?)", (version_id, "anomaly", str(anomaly_id), "original")
                )

        conn.execute(
            "INSERT INTO audit_log(case_id,actor,action,target_type,target_id,occurred_at_utc,details_json) "
            "VALUES(?,?,?,?,?,?,?)",
            (case["case_id"], "halley-import", "sync_pdf_sources", "evidence_version", str(version_id), now,
             json_text({"dataset_version": version, "source_files": len(source_ids), "events_seen": len(events)})),
        )
        conn.commit()
        return inserted_sources, inserted_events, inserted_anomalies


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=ROOT / "data")
    parser.add_argument("--events", type=Path, default=ROOT / "data/live/normalized-events.jsonl")
    parser.add_argument("--case", type=Path, default=ROOT / "data/live/case.json")
    parser.add_argument("--db", type=Path, default=ROOT / "data/halley7.sqlite")
    args = parser.parse_args()
    case = json.loads(args.case.read_text(encoding="utf-8"))
    events = [json.loads(line) for line in args.events.read_text(encoding="utf-8").splitlines() if line.strip()]
    counts = save(case, events, args.data.resolve(), args.db.resolve())
    print(f"SQLite: {counts[0]} archivos nuevos, {counts[1]} eventos nuevos, {counts[2]} anomalías nuevas.")
    print(f"Snapshot guardado: {case['dataset_version']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
