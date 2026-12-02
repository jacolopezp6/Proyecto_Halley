# Guion de sustentación — Integrante 2

## Explicación de C2 (Prolog)

1. Mostrar `halley7.pl`: cada pregunta se resuelve sobre una lista de hechos/snapshot; no hay base mutable global.
2. Explicar `answer(Status, Summary, EvidenceIds, Assumptions)` y por qué la ausencia de evidencia es `unknown`.
3. Mostrar `route_feasible/6`: la búsqueda de rutas simples usa visitados para detener ciclos y suma dos minutos por pasillo.
4. Explicar tarjeta: titularidad no es lo mismo que permiso; una denegación explícita sí permite `impossible`.
5. Demostrar límites físicos: apagón desactiva registros, puertas internas se desbloquean; P8 abre por palanca; ninguna de esas condiciones identifica al actor.
6. Mostrar que `presence_count` no participa en inferencia de identidad.

## Explicación de C5 (persistencia)

1. Mostrar el esquema y cómo `original_record` guarda la línea cruda, ordinal y SHA-256.
2. Intentar `UPDATE` y `DELETE` en un original: ambos deben fallar por trigger.
3. Mostrar `append_correction`: crea versión hija y registra corrección nueva.
4. Mostrar `forensic_query` y `query_evidence`: respuesta histórica enlazada a versión y referencias.
5. Reconstruir una consulta seleccionando la versión y vista originales/corregidas.

## Preguntas que debes poder responder

- ¿Por qué un conteo de presencia no prueba que Irene estaba allí? Porque reporta cantidad, no identidad.
- ¿Por qué no decir imposible cuando no hay evento? Porque ausencia de registro no prueba ausencia física, más aún con apagón o puertas sin lector.
- ¿Cómo se evita el ciclo infinito? Cada ruta es simple y mantiene módulos visitados.
- ¿Por qué guardar un hash? Para detectar alteración del texto al recalcular y comparar el SHA-256.
- ¿Cómo se corrige un reloj? Se conserva la lectura original y se agrega una corrección versionada con motivo y autor.
- ¿Cómo repetir una respuesta antigua? Reutilizando query, versión de evidencia, vista, supuestos e IDs de respaldo.
