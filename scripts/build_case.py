#!/usr/bin/env python3
"""Assemble the immutable Prolog case snapshot from Haskell's normalized events."""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import sqlite3
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
PERMISSION_END = 253_402_300_799  # end of year 9999; static permissions have no time window in the source.


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open("r", encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def corrections_for(db_path: Path, case_id: str) -> tuple[list[tuple[str, dict[str, Any]]], str | None]:
    if not db_path.exists():
        raise FileNotFoundError(f"No existe la base {db_path}; inicialízala y sincroniza los datos primero.")
    with sqlite3.connect(db_path) as conn:
        rows = conn.execute(
            "SELECT c.event_id,c.correction_json,v.dataset_version "
            "FROM correction c JOIN evidence_version v USING(evidence_version_id) "
            "WHERE v.case_id=? ORDER BY v.evidence_version_id,c.correction_id",
            (case_id,),
        ).fetchall()
    corrections = [(event_id, json.loads(patch)) for event_id, patch, _ in rows]
    return corrections, rows[-1][2] if rows else None


def build_case(events_path: Path, data_root: Path, view: str = "original", db_path: Path | None = None) -> dict[str, Any]:
    station = read_csv(data_root / "reference" / "estacion.csv")
    personnel = read_csv(data_root / "reference" / "personal.csv")
    events = [json.loads(line) for line in events_path.read_text(encoding="utf-8").splitlines() if line.strip()]

    modules: set[str] = set()
    passages: list[dict[str, Any]] = []
    doors: list[dict[str, Any]] = []
    doors_by_id: dict[str, dict[str, str]] = {}
    for row_number, row in enumerate(station, start=2):
        door_id = row["puerta"].strip()
        left, right = row["modulo_1"].strip(), row["modulo_2"].strip()
        modules.update((left, right))
        evidence_id = f"estacion.csv#{row_number}"
        passages.append({"from": left, "to": right, "minutes": 2, "evidence_id": evidence_id})
        door = {
            "id": door_id,
            "type": "emergency" if door_id == "P8" else "normal",
            "reader": "reader" if row["lector_tarjeta"].strip().lower() == "si" else "no_reader",
            "internal": door_id != "P8",
            "emergency_lever": door_id == "P8",
            "evidence_id": evidence_id,
        }
        doors.append(door)
        doors_by_id[door_id] = row

    card_holders: list[dict[str, str]] = []
    card_permissions: list[dict[str, Any]] = []
    for row_number, person in enumerate(personnel, start=2):
        card = person["tarjeta"].strip()
        person_id = card
        evidence_id = f"personal.csv#{row_number}"
        card_holders.append({"card_id": card, "person_id": person_id, "evidence_id": evidence_id})
        for door_id in person["accesos"].split():
            door = doors_by_id.get(door_id)
            if not door or door["lector_tarjeta"].strip().lower() != "si":
                continue
            for module in (door["modulo_1"].strip(), door["modulo_2"].strip()):
                card_permissions.append({
                    "card_id": card,
                    "module_id": module,
                    "from_epoch": 0,
                    "to_epoch": PERMISSION_END,
                    "door_id": door_id,
                    "evidence_id": evidence_id,
                })

    hashes = sorted({
        item.get("provenance", {}).get("sha256")
        for item in events
        if item.get("provenance", {}).get("sha256")
    })
    if view not in {"original", "corrected"}:
        raise ValueError("La vista debe ser original o corrected")
    dataset_version = "sha256:" + hashlib.sha256("\n".join(hashes).encode("ascii")).hexdigest()
    if view == "corrected":
        if db_path is None:
            raise ValueError("La vista corrected requiere una base SQLite (--db)")
        corrections, corrected_version = corrections_for(db_path, "Halley-7")
        events_by_id = {str(item.get("event_id") or item.get("id")): item for item in events}
        for event_id, patch in corrections:
            event = events_by_id.get(str(event_id))
            if event is None:
                raise ValueError(f"La corrección apunta a un evento que no existe en el snapshot: {event_id}")
            event.update(patch)
        if corrected_version:
            dataset_version = corrected_version
    prolog_events = [
        event for event in events
        if event.get("type") in {"card_access", "presence_count"}
        and event.get("validation_status") == "valid"
        and event.get("time_certainty") == "exact"
        and isinstance(event.get("timestamp_epoch"), int)
    ]

    energy = json.loads((data_root / "raw" / "energia.json").read_text(encoding="utf-8-sig"))
    records = energy.get("registros", [])
    cuts: list[dict[str, Any]] = []
    for index, record in enumerate(records):
        if record.get("tipo") != "corte":
            continue
        restore = next((item for item in records[index + 1:] if item.get("tipo") == "restablecido"), None)
        start_event = next((item for item in events if item.get("source_id") == "energia.json" and item.get("time_original") == record.get("ts")), None)
        end_event = next((item for item in events if restore and item.get("source_id") == "energia.json" and item.get("time_original") == restore.get("ts")), None)
        if start_event and end_event and isinstance(start_event.get("timestamp_epoch"), int) and isinstance(end_event.get("timestamp_epoch"), int):
            cuts.append({
                "from_epoch": start_event["timestamp_epoch"],
                "to_epoch": end_event["timestamp_epoch"],
                "affected_modules": record.get("afecta", []),
                "evidence_id": start_event["id"],
                "restoration_evidence_id": end_event["id"],
            })

    return {
        "case_id": "Halley-7",
        "dataset_version": dataset_version,
        "evidence_view": view,
        "source_note": "Datos de entrada transcritos del Anexo A del PDF, única fuente disponible para este proyecto.",
        "time_standard": "UTC",
        "topology_complete": len(station) == 8 and len(modules) == 8,
        "exclusive_location": False,
        "card_exclusive": False,
        "permission_time_assumption": "personal.csv no fija vigencias; el rango entero representa solo el permiso estático indicado, no prueba posesión de la tarjeta.",
        "modules": sorted(modules),
        "passages": passages,
        "doors": doors,
        "card_holders": card_holders,
        "card_permissions": card_permissions,
        "power_cuts": cuts,
        "events": prolog_events,
        "excluded_event_count": len(events) - len(prolog_events),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--events", type=Path, default=ROOT / "data/live/normalized-events.jsonl")
    parser.add_argument("--data", type=Path, default=ROOT / "data")
    parser.add_argument("--output", type=Path, default=ROOT / "data/live/case.json")
    parser.add_argument("--db", type=Path, default=ROOT / "data/halley7.sqlite")
    parser.add_argument("--view", choices=("original", "corrected"), default="original")
    args = parser.parse_args()
    case = build_case(args.events, args.data, args.view, args.db)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(case, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Caso Prolog ({args.view}): {args.output} | {len(case['events'])} eventos temporales utilizables | {case['dataset_version']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
