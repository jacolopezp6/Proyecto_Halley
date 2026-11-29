| pregunta respuesta |

pregunta := 'Donde estaba Irene a las 02:00?'.

respuesta := ZnClient new
    post: 'http://127.0.0.1:8081/consulta'
    contents: pregunta.

Transcript show: respuesta; cr.
