# Consultas forenses C2 y semántica

## Contrato de respuesta

Las consultas Prolog devuelven `answer(Status, Summary, EvidenceIds, Assumptions)`. No devuelven únicamente un booleano.

| Estado | Cuándo se usa | Qué no significa |
|---|---|---|
| `possible` | Hay evidencia compatible con la hipótesis/acción. | No significa certeza absoluta ni identidad si la fuente no la mide. |
| `impossible` | Hay una contradicción positiva o una restricción lógica probada bajo topología completa. | No significa simplemente “no encontré filas”. |
| `unknown` | La evidencia es insuficiente, ambigua, contradictoria o la topología está incompleta. | No significa falso. |

## Predicados públicos

- `who_could_be_in_module(KB, Module, FromEpoch, ToEpoch, Answer)`: personas con observación individual o tarjeta asociada en el intervalo.
- `person_at(KB, Person, Module, Timestamp, ToleranceSeconds, Answer)`: evalúa observaciones individuales; solo descarta una ubicación por observación en otro módulo cuando existe `exclusive_location(true)`.
- `where_person(KB, Person, Timestamp, ToleranceSeconds, Answer)`: devuelve un módulo cuando hay una única observación compatible; ante varias, `unknown`.
- `route_feasible(KB, From, To, AvailableMinutes, Status, Answer)`: busca ruta simple con dos minutos por conexión según el grafo suministrado.
- `card_use_assessment(KB, Person, Card, Module, Timestamp, Answer)`: separa titularidad, permiso vigente y denegación explícita.
- `door_access_assessment(KB, Door, Timestamp, Answer)`: trata puertas sin lector, apagón y palanca P8 sin atribuir identidad no observada.

## Reglas críticas del enunciado

1. Topología: COM-DOR-LAB-A-LAB-B-GEN-RAD-COM y conexiones GEN-ALM-EXT. `passage/4` representa cada conexión; la regla de coste es 2 minutos.
2. Ciclos: la búsqueda registra los módulos visitados; no recorre un ciclo indefinidamente.
3. Apagón: los lectores no registran y las puertas internas se desbloquean por seguridad. La apertura no identifica al actor.
4. P8: la palanca de emergencia permite abrir sin tarjeta ni registro; tampoco identifica al actor.
5. P1/P6: sin lector, no puede inferirse identidad por ausencia o presencia de eventos de tarjeta.
6. Presencia: un conteo informa cantidad de personas, nunca quiénes son.
7. Sensores: cada dispositivo se interpreta solo dentro de lo que mide. Radio/temperatura con batería durante apagón no se convierten por sí solos en identificación individual.
8. Tiempo: solo `exact` entra a consultas de intervalo exacto. `approximate` y `unresolved` quedan visibles en custodia y anomalías.

## Ejemplos ejecutables

`prolog/demo_case.pl` usa IDs `demo-*` sintéticos:

```prolog
?- demo_kb(KB), route_feasible(KB, com, 'lab-b', 6, Status, Answer).
Status = possible.

?- demo_kb(KB), route_feasible(KB, com, 'lab-b', 5, Status, Answer).
Status = impossible.

?- demo_kb(KB), who_could_be_in_module(KB, 'LAB-A', 1100, 1300, Answer).
```

La fixture no se debe citar como respaldo de una conclusión real del caso.
