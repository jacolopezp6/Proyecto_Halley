# Cliente Smalltalk para investigadores

`HalleyInvestigator.st` implementa el cliente de investigadores: consultas concurrentes a Prolog, recepción de avisos por lecturas nuevas del servicio Java y generación de un informe que puede incorporar la cronología de ingesta.

Para ejecutar el sistema, carga `HalleyInvestigator.st`.

## Ejecución

1. Desde la raíz, inicia `start_project.ps1` y espera a que anuncie las direcciones locales de Java y Prolog.
2. Abre Pharo, crea un Playground y evalúa `CodeImporter evaluateFileNamed: 'RUTA_COMPLETA\src\smalltalk\HalleyInvestigator.st'` usando la ruta real de esta carpeta.
3. Ejecuta `HalleyInvestigator concurrentRouteDemonstration` para iniciar dos consultas desde procesos separados. Para indicar otra URL de Prolog en pruebas, usa `HalleyInvestigator concurrentRouteDemonstrationAt: 'http://127.0.0.1:8081'`.
4. Para seguir una evidencia, crea un investigador y registra una suscripción con `subscribeToEvidenceMatching:do:`. Para eventos en vivo usa `subscribeToLiveEventsMatching:do:` y `watchNewLiveEvidenceEvery:`; `stopWatchingLiveEvidence` detiene el sondeo.
5. `writeReportTo:incorporatingTimelineFrom:` escribe un informe con las respuestas seleccionadas y la cronología Haskell.

Los endpoints son `http://127.0.0.1:8081` (Prolog) y `http://127.0.0.1:8082/v1/events` (Java). Para que nuevas lecturas se incluyan en el razonamiento, reinicia el lanzador y reconstruye la vista. El cliente fue cargado y probado en Pharo 14 con dos consultas concurrentes y registro de respuestas en SQLite.

