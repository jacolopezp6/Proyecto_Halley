| respuesta |

respuesta := ZnClient new get: 'http://127.0.0.1:8081/respuesta_prueba.txt'.

Transcript show: respuesta; cr.
