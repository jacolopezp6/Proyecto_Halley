# C5 — Modelo de custodia e historial

## Objetivo

Mantener una cadena verificable desde el archivo recibido hasta cada afirmación consultada, sin alterar el material original. Las correcciones son nuevas anotaciones versionadas y las respuestas históricas conservan el snapshot que las produjo.

## Entidades

| Tabla | Propósito | Inmutabilidad |
|---|---|---|
| `forensic_case` | Caso y metadatos generales. | No se usa para guardar cambios de evidencia. |
| `source_file` | Nombre, formato, hash del archivo, referencia temporal. | Append-only mediante triggers. |
| `original_record` | Texto/fila original, orden, SHA-256 y recepción. | Append-only; UPDATE/DELETE bloqueados. |
| `normalized_event` | Interpretación estructurada vinculada al original. | Append-only; una nueva interpretación no sobrescribe la anterior. |
| `anomaly` | Diagnóstico de corrupción, duplicado, conflicto o ambigüedad. | Append-only. |
| `evidence_version` | Snapshot lógico del caso y relación con versión padre. | Append-only. |
| `version_evidence` | Inventario de fuentes, originales, eventos, anomalías y correcciones incluidos en cada snapshot. | Append-only.
| `correction` | Propuesta/corrección, motivo, autor y nueva versión. | Append-only. |
| `forensic_query` | Pregunta, hora, versión consultada, vista y respuesta. | Append-only. |
| `query_evidence` | Evidencias que apoyan, contradicen o contextualizan la respuesta. | Sin actualización de la relación histórica. |
| `audit_log` | Actor, acción, objetivo y fecha UTC. | Solo inserciones desde la aplicación. |

## Ingesta

1. Calcular SHA-256 del archivo fuente y registrar su metadato.
2. Guardar cada registro recibido sin normalizarlo ni descartar duplicados/corruptos.
3. Calcular SHA-256 de cada texto original y registrar número de fila/posición.
4. Ejecutar normalización como un paso adicional. Si hay error, escribir `anomaly` y mantener el original.
5. Asociar el evento con `original_record_id`; guardar certeza temporal y estado de validación.

## Corrección sin sobrescritura

Una corrección crea una fila en `evidence_version` con `parent_version_id` y una fila `correction` que referencia el original/evento afectado, el JSON corregido, razón, autor y fecha. El contenido original no se toca. La versión corregida y la original pueden seleccionarse para una consulta posterior.

## Reconstrucción histórica

Cada versión mantiene su inventario en `version_evidence`. Al crear una versión hija se copian las referencias de la versión padre y se agregan las nuevas; no se edita el inventario anterior. Las correcciones se incorporan como referencias `evidence_type='correction'` con vista `corrected`; las consultas `original` no aplican esa capa. Toda respuesta se guarda con `evidence_version_id`, `evidence_view`, `query_json`, `result_json`, `assumptions_json` e IDs de evidencia en `query_evidence`. Para reproducir una respuesta, cargar la misma versión y la misma vista, y ejecutar la misma consulta con la versión de motor registrada.

## Integridad y límites

- SHA-256 detecta cambios en el contenido cuando se vuelve a calcular y comparar; no demuestra por sí solo la autenticidad de quien generó el archivo.
- Los triggers de SQLite bloquean actualizaciones/borrados accidentales desde la conexión normal; un administrador que reemplace el archivo físico o altere el esquema aún puede manipular una SQLite. Para producción, respaldar archivo, restringir permisos de sistema, registrar auditoría fuera de la base y evaluar una BD con roles/controles más fuertes.
- El PDF exige preservar originales, pero no impone algoritmo; SHA-256 más triggers es una propuesta verificable de implementación.
