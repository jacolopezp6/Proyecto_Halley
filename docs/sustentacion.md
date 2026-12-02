# Guion de sustentación del Proyecto Halley-7

## Demostración propuesta (25 minutos)

1. **Problema y fuentes (3 min):** presentar el Anexo A del PDF y explicar que los archivos incluidos son transcripciones fieles, con anomalías y precisión temporal preservadas.
2. **Arquitectura (4 min):** explicar el flujo Haskell → JSONL → SQLite/vista → Prolog, el servicio Java para eventos en vivo y el cliente de investigadores en Smalltalk/Pharo.
3. **Ingesta (4 min):** enseñar `data/live/report.md`, eventos normalizados, errores, duplicados y trazabilidad por archivo/fila/hash.
4. **Inferencia (5 min):** demostrar una ruta posible/imposible y una pregunta cuya respuesta es desconocida; citar IDs de evidencia y supuestos.
5. **Concurrencia y eventos (3 min):** mostrar dos consultas y una lectura nueva recibida por Java, junto con el spool durable y la política de reintentos.
6. **Custodia (4 min):** mostrar originales inmutables, una corrección separada, vista original y corregida y la recuperación de una respuesta histórica desde SQLite.
7. **Cierre (2 min):** explicar límites de los datos transcritos, decisiones técnicas y lo que valida cada prueba.

## Preguntas técnicas que debe dominar el equipo

- ¿Por qué una cantidad de personas no identifica a un individuo? Porque el registro agregado no contiene identidad.
- ¿Por qué la ausencia de un evento no siempre demuestra imposibilidad? Por pérdida de energía, ausencia de lector o incertidumbre de cobertura.
- ¿Cómo se evita perder trazabilidad al corregir una hora? El original permanece inmutable y la corrección se agrega como versión separada con motivo y autor.
- ¿Cómo se reconstruye una respuesta previa? Se leen de SQLite la solicitud, respuesta exacta, vista/versión de evidencia y sus referencias.
- ¿Por qué se eligió SQLite? La especificación pide una base de datos elegida por el equipo; SQLite simplifica la ejecución local sin servidor ni DSN.
- ¿Qué representa el conjunto de datos? Transcripciones del Anexo A, no los archivos digitales originales del curso.

El cliente Smalltalk fue cargado y ejecutado en Pharo 14; la comprobación de entrega realizó dos consultas concurrentes contra Prolog y confirmó su persistencia en SQLite. Para la exposición, repitan la demostración desde la imagen Pharo del equipo.
