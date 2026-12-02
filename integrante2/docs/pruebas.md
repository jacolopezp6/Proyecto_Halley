# Plan y matriz de pruebas

| Caso | Entrada | Resultado esperado | Prueba |
|---|---|---|---|
| Alias LAB_B/LAB-B | Dos formas del mismo código | `lab-b` canónico | `normalize_lab_b_*` |
| Presencia agregada | `presence_count/4` sin observación individual | `unknown`, sin personas | `aggregate_presence_does_not_identify_person` |
| Ruta en el límite | COM a LAB-B en 6 min, 3 conexiones | `possible` | `route_exactly_six_minutes` |
| Ruta demasiado rápida | La misma ruta en 5 min | `impossible` con topología completa | `route_too_fast_is_impossible_when_topology_complete` |
| Grafo cíclico | Anillo con retorno a COM | termina | `cyclic_graph_terminates` |
| Topología incompleta | Sin conexión registrada | `unknown` | `disconnected_in_incomplete_topology_is_unknown` |
| Tarjeta autorizada | Titular + permiso temporal | `possible` y dos evidencias | `card_permission_possible` |
| Tarjeta denegada | Denegación explícita | `impossible` | `explicit_card_denial_is_impossible` |
| P8 | Palanca de emergencia | apertura posible sin identificar actor | `p8_emergency_lever_opens_without_card` |
| Apagón | Puerta interna y ventana de corte | desbloqueo por seguridad, actor desconocido | `internal_doors_unlock_during_blackout` |
| Sin lector | P1/P6 | no hay trazabilidad por tarjeta | `no_reader_means_no_card_trace` |
| Contradicción | Dos observaciones distintas simultáneas | `unknown` por conflicto | `conflicting_observations_do_not_force_answer` |
| Sin datos | Consulta sin hechos | `unknown`, no falso | `no_data_is_unknown_not_false` |

## Prueba de custodia

`python scripts/verify_db.py --db data/halley7.sqlite` verifica hash SHA-256 del texto de prueba y que los triggers bloqueen `UPDATE` y `DELETE`. La transacción se revierte al terminar. No sustituye pruebas de backup, permisos del sistema operativo ni auditoría externa.

## Criterios de aceptación del plan (Integrante 2)

- El motor termina con el anillo cíclico y respeta dos minutos por conexión.
- Cada respuesta incluye referencias de evidencia; desconocido no se devuelve como falso.
- Apagón, desbloqueo interno, P8, P1/P6 y límites de sensores están modelados sin atribuciones no observadas.
- Una corrección añade versión y no sobrescribe el original.
- La consulta histórica conserva la versión, vista, respuesta y evidencias.
- Las pruebas con datos reales se ejecutan después de recibir los ocho archivos y deben adjuntarse como log/captura.
