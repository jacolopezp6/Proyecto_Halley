
(Object << #Investigador
    slots: { #codigo . #preguntas . #suscripciones . #respuestas };
    package: 'Halley7') install.

Investigador compile: 'initialize
    super initialize.
    preguntas := OrderedCollection new.
    respuestas := OrderedCollection new.
    suscripciones := OrderedCollection new
'.

Investigador compile: 'codigo: unCodigo
    codigo := unCodigo
'.

Investigador compile: 'codigo
    ^ codigo
'.

Investigador compile: 'agregarPregunta: unaPregunta
    preguntas add: unaPregunta
'.

Investigador compile: 'preguntas
    ^ preguntas
'.

Investigador compile: 'mostrarPreguntas
    Transcript show: codigo; cr.
    preguntas do: [ :pregunta |
        Transcript show: pregunta; cr
    ]
'.

Investigador compile: 'suscribirseA: unaPregunta
    (preguntas includes: unaPregunta) ifTrue: [
        (suscripciones includes: unaPregunta) ifFalse: [
            suscripciones add: unaPregunta
        ]
    ]
'.

Investigador compile: 'suscripciones
    ^ suscripciones
'.

Investigador compile: 'notificarPregunta: unaPregunta evidencia: unaEvidencia
    (suscripciones includes: unaPregunta) ifTrue: [
        Transcript show: ''Alerta para '', codigo; cr.
        Transcript show: ''Pregunta: '', unaPregunta; cr.
        Transcript show: ''Nueva evidencia: '', unaEvidencia; cr
    ]
'.

Investigador compile: 'consultar: unaPregunta
    | respuesta |

    respuesta := ZnClient new
        post: ''http://127.0.0.1:8081/consulta''
        contents: unaPregunta.

    self agregarPregunta: unaPregunta.
    respuestas add: (unaPregunta, '' -> '', respuesta).

    Transcript show: codigo, '': '', respuesta; cr
'.

Investigador compile: 'respuestas
    ^ respuestas
'.