# Contrato de eventos e integración

## Envoltura común

Cada evento normalizado debe conservar como mínimo:

| Campo | Tipo | Regla |
|---|---|---|
| `id` | texto | Identificador único y estable del evento normalizado. |
| `timestamp_epoch` | entero o `null` | Instante UTC en segundos Unix; `null` cuando no se puede resolver. |
| `raw_timestamp` | texto | Valor temporal original tal como llegó. |
| `time_certainty` | `exact`, `approximate`, `unresolved` | No inventar precisión. |
| `type` | texto | Tipo de evento reconocido. |
| `source_id` | texto/entero | Fuente de origen. |
| `original_record_id` | texto/entero | Referencia al registro original inmutable. |
| `validation_status` | `valid`, `ambiguous`, `rejected`, `conflicting` | Un registro inválido no se borra. |
| `problem` | texto o `null` | Diagnóstico de anomalía si aplica. |
| `related_refs` | arreglo | Referencias relacionadas (persona, puerta, tarjeta, módulo…). |
| `payload` | objeto | Datos específicos del tipo de evento. |

Ejemplo de estructura (IDs ficticios; no es evidencia real):

```json
{
  "id": "demo-access-01",
  "timestamp_epoch": 1250,
  "raw_timestamp": "2031-01-01T00:20:50Z",
  "time_certainty": "exact",
  "type": "card_access",
  "source_id": "demo-tarjetas",
  "original_record_id": "demo-original-08",
  "validation_status": "valid",
  "problem": null,
  "related_refs": ["card-demo-01", "P2", "LAB-A"],
  "payload": {
    "card_id": "card-demo-01",
    "door_id": "P2",
    "module_id": "LAB-A",
    "direction": "enter",
    "access_result": "granted"
  }
}
```

## Tipos que entiende el adaptador Prolog

El archivo de caso aceptado por `event_adapter.pl` tiene un objeto raíz con `case_id`, `topology_complete`, `modules`, `passages`, `doors`, `card_holders`, `card_permissions`, `power_cuts` y `events`. La fixture `tests/fixtures/case_contract_demo.json` es el ejemplo ejecutable.

- `person_observation`: `payload.person_id` y `payload.module_id`. Solo debe usarse si la fuente realmente identifica a la persona. **El CSV de presencia que informa cantidad no debe convertirse a este tipo.**
- `card_access`: `payload.card_id`, `payload.door_id`, `payload.module_id`, `payload.direction` (`enter`/`exit`) y `payload.access_result` (`granted`/`denied`/`unknown`). Solo `granted` respalda una entrada; un intento denegado no demuestra que la persona cruzó. Requiere tiempo exacto y validación `valid` para inferencias temporales exactas.
- `presence_count`: `payload.module_id`, `payload.count`. Se conserva como conteo agregado, nunca como identidad.
- Los tipos no reconocidos o ambiguos se conservan en C5, pero el adaptador no los usa para deducir ubicaciones exactas.

Las relaciones estáticas del objeto raíz tienen `evidence_id` para que toda conclusión pueda citar su respaldo. `passages[].minutes` debe ser 2 de acuerdo con la regla del plan; cualquier excepción debe aprobarse y documentarse por el equipo.

## Respuesta de C2

```json
{
  "status": "possible | impossible | unknown",
  "summary": "Explicación breve y verificable",
  "evidence_ids": ["event-17", "permission-4"],
  "evidence_version": 3,
  "assumptions": []
}
```

- `possible`: existe respaldo compatible.
- `impossible`: existe una contradicción/limitación probada bajo reglas y topología declaradas completas.
- `unknown`: falta evidencia, hay ambigüedad/conflicto o la topología está incompleta. Nunca convertir desconocido en falso.
