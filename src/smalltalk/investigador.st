
(Object << #Investigador
    slots: { #codigo . #preguntas . #suscripciones };
    package: 'Halley7') install.

Investigador compile: 'initialize
    super initialize.
    preguntas := OrderedCollection new.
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
