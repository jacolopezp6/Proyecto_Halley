
| investigador1 investigador2 pregunta terminado |

pregunta := 'Donde estaba Irene?'.
terminado := Semaphore new.

investigador1 := Investigador new.
investigador1 codigo: 'INV-001'.

investigador2 := Investigador new.
investigador2 codigo: 'INV-002'.

[
    [ investigador1 consultar: pregunta ]
        ensure: [ terminado signal ]
] fork.

[
    [ investigador2 consultar: pregunta ]
        ensure: [ terminado signal ]
] fork.

terminado wait.
terminado wait.

Transcript show: 'Respuestas INV-001: ',
    investigador1 respuestas size printString; cr.

Transcript show: 'Respuestas INV-002: ',
    investigador2 respuestas size printString; cr.

Transcript show: 'Respuestas iguales: ',
    (investigador1 respuestas first = investigador2 respuestas first)
        printString; cr.
