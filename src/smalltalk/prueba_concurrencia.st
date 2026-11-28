
| investigador1 investigador2 pregunta terminado |

pregunta := 'Donde estaba Irene?'.
terminado := Semaphore new.

investigador1 := Investigador new.
investigador1 codigo: 'INV-001'.

investigador2 := Investigador new.
investigador2 codigo: 'INV-002'.

[
    investigador1 agregarPregunta: pregunta.
    terminado signal.
] fork.

[
    investigador2 agregarPregunta: pregunta.
    terminado signal.
] fork.

terminado wait.
terminado wait.

Transcript show: investigador1 codigo, ': ', investigador1 preguntas first; cr.
Transcript show: investigador2 codigo, ': ', investigador2 preguntas first; cr.
