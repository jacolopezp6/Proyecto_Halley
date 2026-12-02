# Contratos vigentes de integración

Este documento describe las interfaces que implementa el proyecto. No propone rutas que no existan en los servicios.

## Haskell → SQLite/Prolog

Haskell lee las seis fuentes y las dos referencias, y escribe `data/live/normalized-events.jsonl` con un evento JSON por línea. Cada línea conserva identificador y fuente, localizador del registro, texto original, valores interpretados, estado de validación, diagnósticos, procedencia/hash y certeza temporal. Los errores, duplicados y conflictos permanecen visibles; no se convierten en datos ausentes.

El lanzador importa originales, eventos y anomalías a SQLite. Prolog consulta el snapshot generado desde esa misma evidencia. Las correcciones se agregan con `scripts/record_correction.py`; la API HTTP no ofrece un endpoint para modificarlas.

## Prolog: consultas

- Salud: `GET http://127.0.0.1:8081/health`.
- Consulta: `POST http://127.0.0.1:8081/v1/queries`, cuerpo JSON con `query_id`, `query_type`, `question` y `params`.
- La vista en ejecución se fija al iniciar (`original` o `corrected`). Una petición puede incluir `evidence_view`; si difiere de la vista del servidor, se rechaza.

Tipos y parámetros admitidos:

| `query_type` | Parámetros en `params` |
|---|---|
| `route_feasible` | `from`, `to`, `available_minutes` |
| `where_person` | `person_id`, `timestamp_epoch`; opcional `tolerance_seconds` |
| `person_at` | `person_id`, `module_id`, `timestamp_epoch`; opcional `tolerance_seconds` |
| `who_could_be_in_module` | `module_id`, `from_epoch`, `to_epoch` |
| `card_use_assessment` | `person_id`, `card_id`, `module_id`, `timestamp_epoch` |
| `door_access_assessment` | `door_id`, `timestamp_epoch` |

La respuesta contiene `query_id`, `case_id`, `query_type`, `status`, `result`, `summary`, `certainty`, `evidence_ids`, `assumptions`, `dataset_version`, `evidence_view` y `requested_at_utc`. Cada respuesta válida se persiste antes de contestar. Estados HTTP de error: 400 para JSON inválido, 422 para consulta inválida y 503 si no se pudo guardar la respuesta.

Ejemplo:

```json
{
  "query_id": "Q-DEMO-1",
  "query_type": "route_feasible",
  "question": "¿Se puede llegar de COM a LAB-B en seis minutos?",
  "params": {"from": "COM", "to": "LAB-B", "available_minutes": 6}
}
```

## Java: lecturas en vivo

- Salud: `GET http://127.0.0.1:8082/health`.
- Listar spool: `GET http://127.0.0.1:8082/v1/events`.
- Registrar: `POST http://127.0.0.1:8082/v1/events`.

El cuerpo exige `event_id`, `event_type`, `source_id`, `source_record_id`, `record_original`, `validation_status`, `occurred_at_utc` y un objeto `content`. `event_type` es `card_read`, `presence_reading` o `temperature_reading`. Tarjeta requiere `content.card_id` y `content.reader_id`; presencia requiere `module` y `count`; temperatura requiere `module` y `temp_c`.

El servicio agrega `ingested_at_utc` y persiste en el spool antes de confirmar. Devuelve 202 al aceptar, 200 para reintento idéntico, 409 si el mismo ID llega con contenido distinto y 422 para un evento inválido.

## Vista corregida

`start_project.ps1 -EvidenceView corrected` inicia el servidor con la vista corregida que prepara SQLite. Las consultas conservan en su historial la vista, la versión y las referencias de evidencia. Para repetir una respuesta registrada, usa `scripts/read_query.py` con su `query_id`.
