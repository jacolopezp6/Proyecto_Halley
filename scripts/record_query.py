#!/usr/bin/env python3
"""Registra una respuesta Prolog de forma idempotente en SQLite."""
from __future__ import annotations

import argparse
import json
import sqlite3
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def json_text(value: object) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", type=Path, default=ROOT / "data/halley7.sqlite")
    args = parser.parse_args()
    envelope = json.load(sys.stdin)
    request = envelope["request"]
    response = envelope["response"]
    query_id = str(response["query_id"])
    case_id = str(response["case_id"])
    dataset_version = str(response["dataset_version"])
    view = str(response.get("evidence_view") or request.get("evidence_view") or "original")
    if view not in {"original", "corrected"}:
        raise ValueError(f"Vista no válida: {view}")

    with sqlite3.connect(args.db) as conn:
        conn.execute("PRAGMA foreign_keys = ON")
        version = conn.execute(
            "SELECT evidence_version_id FROM evidence_version "
            "WHERE case_id=? AND dataset_version=? ORDER BY evidence_version_id DESC LIMIT 1",
            (case_id, dataset_version),
        ).fetchone()
        if not version:
            raise ValueError(f"La versión {dataset_version} no está guardada en C5")
        request_json, response_json = json_text(request), json_text(response)
        existing = conn.execute(
            "SELECT query_json,result_json FROM forensic_query WHERE query_id=?", (query_id,)
        ).fetchone()
        if existing:
            if existing != (request_json, response_json):
                raise ValueError(f"El query_id {query_id} ya existe con otra pregunta/respuesta")
            print("already-recorded")
            return 0

        cur = conn.execute(
            "INSERT INTO forensic_query(query_id,case_id,query_text,query_json,requested_at_utc,"
            "evidence_version_id,evidence_view,status,result_json,assumptions_json,engine_version) "
            "VALUES(?,?,?,?,?,?,?,?,?,?,?)",
            (query_id, case_id, str(request.get("question", "")), request_json,
             str(response.get("requested_at_utc") or now()), version[0], view,
             str(response["status"]), response_json,
             json_text(response.get("assumptions", [])), "halley-prolog/1"),
        )
        for evidence_id in response.get("evidence_ids", []):
            found = conn.execute(
                "SELECT 1 FROM normalized_event WHERE event_id=?", (str(evidence_id),)
            ).fetchone()
            evidence_type = "event" if found else "source"
            conn.execute(
                "INSERT OR IGNORE INTO query_evidence(query_id,evidence_type,evidence_id,relationship) "
                "VALUES(?,?,?,?)", (query_id, evidence_type, str(evidence_id), "supports")
            )
        conn.execute(
            "INSERT INTO audit_log(case_id,actor,action,target_type,target_id,occurred_at_utc,details_json) "
            "VALUES(?,?,?,?,?,?,?)",
            (case_id, "halley-prolog", "record_query", "forensic_query", query_id, now(),
             json_text({"evidence_version_id": version[0], "dataset_version": dataset_version, "evidence_view": view})),
        )
        conn.commit()
    print("recorded")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
