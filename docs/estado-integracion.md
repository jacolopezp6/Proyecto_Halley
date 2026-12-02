# Estado de integración frente al PDF principal

| Criterio | Implementación | Evidencia/verificación |
|---|---|---|
| C1: integrar las seis fuentes | Haskell procesa las transcripciones y conserva filas problemáticas, procedencia y certeza; no convierte las referencias en fuentes de hechos | `data/live/report.md`, `data/live/normalized-events.jsonl`, pruebas Haskell |
| C2: responder con honestidad | Prolog devuelve estado, explicación, evidencias y supuestos; distingue `unknown`, `possible` e `impossible` según la evidencia disponible | pruebas lógicas e integración HTTP |
| C3: recibir lecturas en vivo | Java confirma tras guardar el evento en spool; claves idempotentes, conflictos y recuperación tras reinicio | pruebas Java |
| C4: concurrencia | Prolog expone servicio HTTP; Smalltalk mantiene preguntas por investigador y lanza consultas en procesos separados | `tests/integration/test_smalltalk.ps1`: dos respuestas separadas y guardadas en SQLite |
| C5: custodia y reconstrucción | SQLite conserva archivos originales y hashes, vistas versionadas, correcciones append-only y consultas con respuesta/evidencias | `scripts/verify_db.py` y `tests/integration/test_prolog_server.ps1` |
| C6: informe del caso | Haskell produce cronología/anomalías; Smalltalk incorpora respuestas con evidencia | `data/live/report.md` y prueba integrada del informe de caso |
| Inicio y comunicación | Un script prepara Haskell, SQLite, Java y Prolog; Pharo se carga como cliente | `start_project.ps1`, instrucciones del README |

## Verificaciones realizadas

- Haskell: pruebas unitarias y procesamiento de las transcripciones del Anexo A; 73 eventos normalizados.
- Prolog: pruebas lógicas y prueba HTTP que guarda la respuesta, recupera historial y comprueba las vistas original/corregida.
- Java: recepción concurrente, spool durable, reintentos, conflicto de identificador y recuperación al reiniciar.
- SQLite: inicialización, sincronización de originales, hash e inmutabilidad.
- Smalltalk: integración aislada con Pharo 14, dos consultas concurrentes, aviso de un evento Java nuevo y generación del informe con cronología y respuestas; SQLite confirmó el historial.

## Alcance y procedencia

Los ocho archivos en `data/raw` y `data/reference` son transcripciones de las seis fuentes y dos referencias que aparecen en el Anexo A. No son los archivos digitales originales entregados por el curso. Los registros de prueba bajo `tests/fixtures/member1-demo` son exclusivamente sintéticos y no forman parte de la evidencia del caso.

El proyecto usa SQLite local como base elegida por simplicidad. No requiere ODBC, DSN, Devart, PostgreSQL ni pgAdmin. El PDF deja la elección de base de datos al equipo. Las decisiones actuales se documentan en `decisiones.md`; no se inventan fechas históricas de reuniones.
