#!/usr/bin/env python3
"""Comprueba SHA-256 y triggers de inmutabilidad con datos temporales revertidos."""
from __future__ import annotations
import argparse
import hashlib
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", default="data/halley7.sqlite")
    args = parser.parse_args()
    db_path = Path(args.db).expanduser().resolve()
    if not db_path.exists():
        raise SystemExit(f"No existe {db_path}. Ejecuta primero scripts/init_db.py")
    with sqlite3.connect(db_path) as conn:
        conn.execute("PRAGMA foreign_keys = ON")
        conn.execute("BEGIN")
        try:
            conn.execute("INSERT INTO forensic_case(case_id,title) VALUES(?,?)", ("__integrity_test__", "Prueba temporal"))
            raw = "registro temporal de verificación – no es evidencia"
            digest = hashlib.sha256(raw.encode("utf-8")).hexdigest()
            cur = conn.execute(
                "INSERT INTO source_file(case_id,file_name,format,content_sha256,time_standard,ingested_at_utc) VALUES(?,?,?,?,?,CURRENT_TIMESTAMP)",
                ("__integrity_test__", "integrity.txt", "text/plain", digest, "UTC"),
            )
            source_id = cur.lastrowid
            cur = conn.execute(
                "INSERT INTO original_record(source_id,record_ordinal,raw_content,sha256,received_at_utc) VALUES(?,?,?,?,CURRENT_TIMESTAMP)",
                (source_id, 1, raw, digest),
            )
            original_id = cur.lastrowid
            stored_raw, stored_hash = conn.execute(
                "SELECT raw_content,sha256 FROM original_record WHERE original_record_id=?", (original_id,)
            ).fetchone()
            calculated = hashlib.sha256(stored_raw.encode("utf-8")).hexdigest()
            assert calculated == stored_hash == digest, "SHA-256 no coincide"
            cur = conn.execute(
                "INSERT INTO evidence_version(case_id,parent_version_id,created_at_utc,change_summary) VALUES(?,NULL,CURRENT_TIMESTAMP,?)",
                ("__integrity_test__", "Snapshot temporal"),
            )
            version_id = cur.lastrowid
            conn.execute(
                "INSERT INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) VALUES(?,?,?,?)",
                (version_id, "original_record", str(original_id), "original"),
            )
            for sql, params in (
                ("UPDATE original_record SET raw_content='alterado' WHERE original_record_id=?", (original_id,)),
                ("DELETE FROM original_record WHERE original_record_id=?", (original_id,)),
                ("UPDATE version_evidence SET evidence_view='corrected' WHERE evidence_version_id=?", (version_id,)),
                ("DELETE FROM version_evidence WHERE evidence_version_id=?", (version_id,)),
            ):
                try:
                    conn.execute(sql, (original_id,))
                except sqlite3.IntegrityError:
                    pass
                else:
                    raise AssertionError("El trigger permitió modificar o borrar el original")
            print("[OK] SHA-256 del original verificado")
            print("[OK] UPDATE bloqueado por trigger")
            print("[OK] DELETE bloqueado por trigger")
            print("[OK] Snapshot versionado e inventario de evidencia inmutables")
            print("[OK] Las pruebas se revertirán; no se conservará la fila temporal")
        finally:
            conn.rollback()
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
