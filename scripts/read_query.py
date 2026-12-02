#!/usr/bin/env python3
"""Recupera del historial la pregunta y respuesta exactas de una consulta."""
from __future__ import annotations

import argparse
import json
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("query_id")
    parser.add_argument("--db", type=Path, default=ROOT / "data/halley7.sqlite")
    args = parser.parse_args()
    with sqlite3.connect(args.db) as conn:
        conn.row_factory = sqlite3.Row
        row = conn.execute(
            "SELECT q.query_id,q.query_json,q.result_json,q.evidence_view,v.dataset_version "
            "FROM forensic_query q JOIN evidence_version v USING(evidence_version_id) "
            "WHERE q.query_id=?", (args.query_id,)
        ).fetchone()
        if row is None:
            raise SystemExit(f"No existe la consulta {args.query_id}")
        links = [dict(item) for item in conn.execute(
            "SELECT evidence_type,evidence_id,relationship FROM query_evidence WHERE query_id=? "
            "ORDER BY evidence_type,evidence_id", (args.query_id,)
        )]
    print(json.dumps({
        "query_id": row["query_id"],
        "dataset_version": row["dataset_version"],
        "evidence_view": row["evidence_view"],
        "request": json.loads(row["query_json"]),
        "response": json.loads(row["result_json"]),
        "evidence_links": links,
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
