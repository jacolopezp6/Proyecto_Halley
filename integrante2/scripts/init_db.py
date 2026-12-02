#!/usr/bin/env python3
"""Inicializa la base SQLite HALLEY-7 sin insertar datos del caso."""
from __future__ import annotations
import argparse
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCHEMA = ROOT / "db" / "schema_sqlite.sql"

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", default="data/halley7.sqlite", help="Ruta del archivo SQLite")
    args = parser.parse_args()
    db_path = Path(args.db).expanduser().resolve()
    db_path.parent.mkdir(parents=True, exist_ok=True)
    sql = SCHEMA.read_text(encoding="utf-8")
    with sqlite3.connect(db_path) as conn:
        conn.execute("PRAGMA foreign_keys = ON")
        conn.executescript(sql)
        foreign_keys = conn.execute("PRAGMA foreign_keys").fetchone()[0]
        tables = conn.execute("SELECT count(*) FROM sqlite_master WHERE type='table'").fetchone()[0]
    print(f"Base creada/verificada: {db_path}")
    print(f"Tablas: {tables} | foreign_keys: {'ON' if foreign_keys else 'OFF'}")
    print("Sin datos de evidencia precargados.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
