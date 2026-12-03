"========================================================================"
"01. LA CLASE: que es un investigador y que datos guarda"

(Object << #HalleyInvestigator
    slots: {
        #codigo . #urlProlog . #urlJava . #preguntas . #respuestas .
        #suscripciones . #suscripcionesEventos . #eventosRecibidos .
        #escucha . #candado . #avisos
    };
    package: 'Halley7') install.

HalleyInvestigator compile: 'initialize
    super initialize.
    urlProlog := ''http://127.0.0.1:8081''.
    urlJava := ''http://127.0.0.1:8082''.
    preguntas := OrderedCollection new.
    respuestas := OrderedCollection new.
    suscripciones := OrderedCollection new.
    suscripcionesEventos := OrderedCollection new.
    eventosRecibidos := Set new.
    candado := Semaphore forMutualExclusion.
    avisos := OrderedCollection new'.

"========================================================================"
"02. DATOS BASICOS DEL INVESTIGADOR"

HalleyInvestigator compile: 'code: unCodigo
    codigo := unCodigo'.

HalleyInvestigator compile: 'code
    ^ codigo'.

HalleyInvestigator compile: 'baseUrl: unaDireccion
    urlProlog := unaDireccion'.

HalleyInvestigator compile: 'liveBaseUrl: unaDireccion
    urlJava := unaDireccion'.

HalleyInvestigator compile: 'questions
    ^ candado critical: [ preguntas copy ]'.

HalleyInvestigator compile: 'answers
    ^ candado critical: [ respuestas copy ]'.

HalleyInvestigator compile: 'queryId
    ^ ''Q-'', UUID new asString'.

"========================================================================"
"03. PREGUNTAS A PROLOG"

HalleyInvestigator compile: 'crearSolicitudTipo: tipo parametros: parametros pregunta: pregunta
    | solicitud |
    solicitud := Dictionary new.
    solicitud at: ''query_id'' put: self queryId.
    solicitud at: ''query_type'' put: tipo.
    solicitud at: ''question'' put: pregunta.
    solicitud at: ''params'' put: parametros.
    ^ solicitud'.

HalleyInvestigator compile: 'enviarSolicitud: solicitud
    | cliente respuestaHttp respuesta |
    cliente := ZnClient new.
    [
        cliente url: urlProlog, ''/v1/queries''.
        cliente entity: (ZnEntity json: (STONJSON toString: solicitud)).
        cliente post.
        respuestaHttp := cliente response.

        respuestaHttp isSuccess ifFalse: [
            self error: ''Prolog no pudo responder. Código del error: '', respuestaHttp code asString
        ].
        respuesta := STONJSON fromString: respuestaHttp contents
    ] ensure: [ cliente close ].
    ^ respuesta'.

HalleyInvestigator compile: 'guardarPregunta: pregunta solicitud: solicitud respuesta: respuesta
    | registro |
    registro := Dictionary new.
    registro at: ''investigator'' put: codigo.
    registro at: ''question'' put: pregunta.
    registro at: ''request'' put: solicitud.
    registro at: ''response'' put: respuesta.

    candado critical: [
        preguntas add: pregunta.
        respuestas add: registro
    ]'.

HalleyInvestigator compile: 'askType: tipo params: parametros question: pregunta
    | solicitud respuesta |
    solicitud := self crearSolicitudTipo: tipo parametros: parametros pregunta: pregunta.
    respuesta := self enviarSolicitud: solicitud.
    self guardarPregunta: pregunta solicitud: solicitud respuesta: respuesta.
    self notifySubscribersFor: respuesta.
    ^ respuesta'.

"========================================================================"
"04. CONSULTA EN SEGUNDO PLANO"

HalleyInvestigator compile: 'askType: tipo params: parametros question: textoPregunta whenComplete: accion
    ^ [ | respuesta |
        respuesta := self askType: tipo params: parametros question: textoPregunta.
        accion value: respuesta
    ] forkAt: Processor userBackgroundPriority'.

"========================================================================"
"05. SUSCRIPCIONES A RESPUESTAS DE PROLOG"

HalleyInvestigator compile: 'subscribeToEvidenceMatching: condicion do: aviso
    candado critical: [
        suscripciones add: (Array with: condicion with: aviso)
    ]'.

HalleyInvestigator compile: 'notifySubscribersFor: respuesta
    | evidencias copia |
    evidencias := respuesta at: ''evidence_ids'' ifAbsent: [ #() ].
    copia := candado critical: [ suscripciones copy ].

    copia do: [ :suscripcion |
        (evidencias anySatisfy: [ :id | suscripcion first value: id ])
            ifTrue: [ suscripcion second value: respuesta ]
    ]'.

"========================================================================"
"06. NUEVAS EVIDENCIAS DE JAVA"

HalleyInvestigator compile: 'subscribeToLiveEventsMatching: condicion do: aviso
    candado critical: [
        suscripcionesEventos add: (Array with: condicion with: aviso)
    ]'.

HalleyInvestigator compile: 'leerEventosJava
    | cliente respuestaHttp eventos |
    cliente := ZnClient new.
    [
        cliente url: urlJava, ''/v1/events''.
        cliente get.
        respuestaHttp := cliente response.

        respuestaHttp isSuccess ifFalse: [
            self error: ''No se pudieron obtener las lecturas de Java.''
        ].
        eventos := STONJSON fromString: respuestaHttp contents
    ] ensure: [ cliente close ].
    ^ eventos'.

HalleyInvestigator compile: 'esEventoNuevo: evento
    | identificador nuevo |
    identificador := evento at: ''event_id''.
    nuevo := false.
    candado critical: [
        (eventosRecibidos includes: identificador) ifFalse: [
            eventosRecibidos add: identificador.
            nuevo := true
        ]
    ].
    ^ nuevo'.

HalleyInvestigator compile: 'pollNewLiveEvidence
    | eventos nuevos |
    eventos := self leerEventosJava.
    nuevos := OrderedCollection new.

    eventos do: [ :evento |
        (self esEventoNuevo: evento) ifTrue: [
            nuevos add: evento
        ]
    ].

    nuevos do: [ :evento |
        self notifyLiveSubscribersFor: evento
    ].
    ^ nuevos size'.

HalleyInvestigator compile: 'notifyLiveSubscribersFor: evento
    | copia |
    copia := candado critical: [ suscripcionesEventos copy ].
    copia do: [ :suscripcion |
        (suscripcion first value: evento)
            ifTrue: [ suscripcion second value: evento ]
    ]'.

"========================================================================"
"07. ESCUCHA AUTOMATICA"

HalleyInvestigator compile: 'watchNewLiveEvidenceEvery: milisegundos
    escucha ifNotNil: [ self error: ''Ya se están revisando las lecturas nuevas.'' ].

    escucha := [
        [ true ] whileTrue: [
            [ self pollNewLiveEvidence ] on: Error do: [ :error |
                Transcript show: ''No se pudieron revisar las lecturas de Java: '', error messageText; cr
            ].
            (Delay forMilliseconds: milisegundos) wait
        ]
    ] forkAt: Processor userBackgroundPriority'.

HalleyInvestigator compile: 'stopWatchingLiveEvidence
    escucha ifNotNil: [
        escucha terminate.
        escucha := nil
    ]'.

"========================================================================"
"08. NOTIFICACIONES GUARDADAS Y SUSCRIPCIONES"

HalleyInvestigator compile: 'join: elementos separatedBy: separador
    | primero |
    primero := true.
    ^ String streamContents: [ :texto |
        elementos do: [ :elemento |
            primero ifFalse: [ texto nextPutAll: separador ].
            texto nextPutAll: elemento asString.
            primero := false
        ]
    ]'.

HalleyInvestigator compile: 'avisos
    ^ candado critical: [ avisos copy ]'.

HalleyInvestigator compile: 'registrarAviso: mensaje
    candado critical: [ avisos add: mensaje ].
    Transcript show: ''Aviso: '', mensaje; cr'.

HalleyInvestigator compile: 'escuchaActiva
    ^ escucha notNil'.

HalleyInvestigator compile: 'cancelarSuscripciones
    self stopWatchingLiveEvidence.
    candado critical: [
        suscripciones removeAll.
        suscripcionesEventos removeAll
    ]'.

"========================================================================"
"09. INFORMES TXT"

HalleyInvestigator compile: 'writeQueryRecordsOn: salida
    self answers do: [ :registro |
        | resultado |
        resultado := registro at: ''response''.
        salida nextPutAll: ''Investigador: '', (registro at: ''investigator'') asString; cr.
        salida nextPutAll: ''Pregunta: '', (registro at: ''question'') asString; cr.
        salida nextPutAll: ''Resultado: '', (resultado at: ''result'') asString; cr.
        salida nextPutAll: ''Estado: '', (resultado at: ''status'') asString; cr.
        salida nextPutAll: ''Certeza: '', (resultado at: ''certainty'') asString; cr.
        salida nextPutAll: ''Version: '', (resultado at: ''dataset_version'') asString; cr.
        salida nextPutAll: ''Evidencias: '', (self join: (resultado at: ''evidence_ids'') separatedBy: '', ''); cr.
        salida nextPutAll: ''Supuestos: '', (self join: (resultado at: ''assumptions'') separatedBy: '', ''); cr; cr
    ]'.

HalleyInvestigator compile: 'writeReportTo: archivo
    archivo writeStreamDo: [ :salida |
        salida nextPutAll: ''INFORME DE CONSULTAS HALLEY-7''; cr; cr.
        self writeQueryRecordsOn: salida
    ].
    ^ archivo'.

HalleyInvestigator compile: 'writeReportTo: archivo incorporatingTimelineFrom: archivoCronologia
    | cronologia |
    cronologia := archivoCronologia readStreamDo: [ :entrada | entrada contents ].
    archivo writeStreamDo: [ :salida |
        salida nextPutAll: cronologia; cr; cr.
        salida nextPutAll: ''CONSULTAS DE INVESTIGADORES''; cr; cr.
        self writeQueryRecordsOn: salida
    ].
    ^ archivo'.

"========================================================================"
"10. DOS INVESTIGADORES A LA VEZ"

HalleyInvestigator class compile: 'concurrentRouteDemonstration
    ^ self concurrentRouteDemonstrationAt: ''http://127.0.0.1:8081'''.

HalleyInvestigator class compile: 'concurrentRouteDemonstrationAt: direccion
    | primero segundo terminado resultados parametros |

    primero := self new.
    primero code: ''INV-001''.
    primero baseUrl: direccion.

    segundo := self new.
    segundo code: ''INV-002''.
    segundo baseUrl: direccion.

    parametros := Dictionary new.
    parametros at: ''from'' put: ''COM''.
    parametros at: ''to'' put: ''LAB-B''.
    parametros at: ''available_minutes'' put: 6.

    terminado := Semaphore new.
    resultados := Array new: 2.

    [
        [ resultados at: 1 put: (primero
            askType: ''route_feasible''
            params: parametros
            question: ''¿Es posible llegar de COM a LAB-B en seis minutos?'')
        ] ensure: [ terminado signal ]
    ] fork.

    [
        [ resultados at: 2 put: (segundo
            askType: ''route_feasible''
            params: parametros
            question: ''¿Es posible llegar de COM a LAB-B en seis minutos?'')
        ] ensure: [ terminado signal ]
    ] fork.

    terminado wait.
    terminado wait.
    ^ { primero. segundo. resultados }'.

"========================================================================"
"11. HERRAMIENTAS PARA EL MENU"

HalleyInvestigator class compile: 'marcaDeTiempo: textoHora
    | partes horas minutos |
    partes := textoHora findTokens: '':''.
    partes size = 2 ifFalse: [ self error: ''Escribe la hora así: 01:30 (HH:MM).'' ].
    horas := partes first asInteger.
    minutos := partes second asInteger.
    ((horas between: 0 and: 23) and: [ minutos between: 0 and: 59 ])
        ifFalse: [ self error: ''Esa hora no es válida. Usa una entre 00:00 y 23:59.'' ].
    ^ 2254780800 + (horas * 3600) + (minutos * 60)'.

HalleyInvestigator class compile: 'textoMenu
    ^ ''HALLEY-7

1. ¿Se puede llegar de un módulo a otro?
2. ¿Dónde estaba una persona?
3. ¿Podía estar alguien en un módulo?
4. ¿Quiénes pudieron estar en un módulo?
5. ¿Una persona tenía permiso para usar su tarjeta?
6. ¿Se podía abrir una puerta?
7. Recibir avisos de nuevas lecturas de Java
8. Recibir avisos sobre una evidencia de Prolog
9. Ver los avisos que he recibido
10. Dejar de recibir avisos
11. Guardar el informe con la cronología
12. Salir

¿Qué opción quieres elegir?'''.

HalleyInvestigator class compile: 'pedirTexto: mensaje
    | dato |
    dato := UIManager default request: mensaje.
    dato ifNil: [ self error: ''Se canceló esta pregunta.'' ].
    dato isEmpty ifTrue: [ self error: ''Faltó escribir un dato.'' ].
    ^ dato'.

HalleyInvestigator class compile: 'pedirNumero: mensaje
    | dato |
    dato := self pedirTexto: mensaje.
    ^ dato asInteger'.

"========================================================================"
"12. EL MENU: BUCLE Y OPCIONES"

HalleyInvestigator class compile: 'iniciarMenu
    | investigador codigo opcion texto |
    codigo := UIManager default request: ''¿Con qué código vas a hacer las consultas? (ej. INV-001)''.
    codigo ifNil: [ ^ self ].
    codigo isEmpty ifTrue: [ codigo := ''INV-001'' ].

    investigador := self new.
    investigador code: codigo.
    opcion := 0.

    [ opcion ~= 12 ] whileTrue: [
        texto := UIManager default request: self textoMenu.
        texto ifNil: [ opcion := 12 ].
        texto ifNotNil: [
            [
                opcion := texto asInteger.
                self ejecutarOpcion: opcion para: investigador
            ] on: Error do: [ :error |
                UIManager default inform: ''No se pudo completar la opción: '', error messageText
            ]
        ]
    ].
    investigador stopWatchingLiveEvidence'.

HalleyInvestigator class compile: 'ejecutarOpcion: opcion para: investigador
    opcion = 1 ifTrue: [ ^ self consultarRecorridoPara: investigador ].
    opcion = 2 ifTrue: [ ^ self consultarUbicacionPara: investigador ].
    opcion = 3 ifTrue: [ ^ self consultarPersonaEnModuloPara: investigador ].
    opcion = 4 ifTrue: [ ^ self consultarPersonasEnModuloPara: investigador ].
    opcion = 5 ifTrue: [ ^ self consultarTarjetaPara: investigador ].
    opcion = 6 ifTrue: [ ^ self consultarPuertaPara: investigador ].
    opcion = 7 ifTrue: [ ^ self suscribirLecturasPara: investigador ].
    opcion = 8 ifTrue: [ ^ self suscribirEvidenciaPara: investigador ].
    opcion = 9 ifTrue: [ ^ self mostrarAvisosDe: investigador ].
    opcion = 10 ifTrue: [ ^ self cancelarSuscripcionesPara: investigador ].
    opcion = 11 ifTrue: [ ^ self guardarInformeConCronologiaPara: investigador ].
    opcion = 12 ifTrue: [ ^ self ].
    UIManager default inform: ''Esa opción no aparece en el menú.'''.

"========================================================================"
"13. LAS SEIS PREGUNTAS DEL MENU"

HalleyInvestigator class compile: 'hacerPreguntaTipo: tipo parametros: parametros pregunta: pregunta para: investigador
    | respuesta |
    respuesta := investigador
        askType: tipo
        params: parametros
        question: pregunta.

    Transcript show: ''Se preguntó: '', pregunta; cr.
    Transcript show: ''Prolog respondió: '', (respuesta at: ''result'') asString; cr.
    Transcript show: ''Quedó como: '', (respuesta at: ''status'') asString; cr.
    Transcript show: ''Estas son las evidencias: '', (respuesta at: ''evidence_ids'') printString; cr; cr.
    UIManager default inform: ''Esto es lo que respondió Prolog:'', String cr, (respuesta at: ''result'') asString'.

HalleyInvestigator class compile: 'consultarRecorridoPara: investigador
    | origen destino minutos parametros pregunta |
    origen := self pedirTexto: ''¿Desde qué módulo se haría el recorrido? (ej. COM)''.
    destino := self pedirTexto: ''¿A qué módulo se quiere llegar? (ej. LAB-B)''.
    minutos := self pedirNumero: ''¿Cuántos minutos hay para llegar? (ej. 6)''.

    parametros := Dictionary new.
    parametros at: ''from'' put: origen.
    parametros at: ''to'' put: destino.
    parametros at: ''available_minutes'' put: minutos.
    pregunta := ''¿Se podía ir de '', origen, '' a '', destino, '' en '', minutos asString, '' minutos?''.

    self hacerPreguntaTipo: ''route_feasible'' parametros: parametros pregunta: pregunta para: investigador'.

HalleyInvestigator class compile: 'consultarUbicacionPara: investigador
    | persona hora parametros pregunta |
    persona := self pedirTexto: ''¿Qué persona quieres revisar? Escribe su código (ej. IV-07)''.
    hora := self pedirTexto: ''¿A qué hora? (14/06/2041, UTC, HH:MM)''.

    parametros := Dictionary new.
    parametros at: ''person_id'' put: persona.
    parametros at: ''timestamp_epoch'' put: (self marcaDeTiempo: hora).
    pregunta := ''¿Dónde podía estar '', persona, '' a las '', hora, ''?''.

    self hacerPreguntaTipo: ''where_person'' parametros: parametros pregunta: pregunta para: investigador'.

HalleyInvestigator class compile: 'consultarPersonaEnModuloPara: investigador
    | persona modulo hora parametros pregunta |
    persona := self pedirTexto: ''¿Qué persona quieres revisar? Escribe su código (ej. IV-07)''.
    modulo := self pedirTexto: ''¿Qué módulo quieres revisar? (ej. GEN)''.
    hora := self pedirTexto: ''¿A qué hora? (14/06/2041, UTC, HH:MM)''.

    parametros := Dictionary new.
    parametros at: ''person_id'' put: persona.
    parametros at: ''module_id'' put: modulo.
    parametros at: ''timestamp_epoch'' put: (self marcaDeTiempo: hora).
    pregunta := ''¿Podía estar '', persona, '' en '', modulo, '' a las '', hora, ''?''.

    self hacerPreguntaTipo: ''person_at'' parametros: parametros pregunta: pregunta para: investigador'.

HalleyInvestigator class compile: 'consultarPersonasEnModuloPara: investigador
    | modulo inicio fin parametros pregunta |
    modulo := self pedirTexto: ''¿Qué módulo quieres revisar? (ej. ALM)''.
    inicio := self pedirTexto: ''¿Desde qué hora? (14/06/2041, UTC, HH:MM)''.
    fin := self pedirTexto: ''¿Hasta qué hora? (14/06/2041, UTC, HH:MM)''.

    parametros := Dictionary new.
    parametros at: ''module_id'' put: modulo.
    parametros at: ''from_epoch'' put: (self marcaDeTiempo: inicio).
    parametros at: ''to_epoch'' put: (self marcaDeTiempo: fin).
    pregunta := ''¿Quiénes pudieron estar en '', modulo, '' entre las '', inicio, '' y las '', fin, ''?''.

    self hacerPreguntaTipo: ''who_could_be_in_module'' parametros: parametros pregunta: pregunta para: investigador'.

HalleyInvestigator class compile: 'consultarTarjetaPara: investigador
    | persona tarjeta modulo hora parametros pregunta |
    persona := self pedirTexto: ''¿Qué persona quieres revisar? Escribe su código (ej. IV-07)''.
    tarjeta := self pedirTexto: ''¿Qué tarjeta quieres revisar? Escribe su código (ej. IV-07)''.
    modulo := self pedirTexto: ''¿Qué módulo quieres revisar? (ej. GEN)''.
    hora := self pedirTexto: ''¿A qué hora? (14/06/2041, UTC, HH:MM)''.

    parametros := Dictionary new.
    parametros at: ''person_id'' put: persona.
    parametros at: ''card_id'' put: tarjeta.
    parametros at: ''module_id'' put: modulo.
    parametros at: ''timestamp_epoch'' put: (self marcaDeTiempo: hora).
    pregunta := ''¿'', persona, '' tenía permiso para usar la tarjeta '', tarjeta, '' en '', modulo, ''?''.

    self hacerPreguntaTipo: ''card_use_assessment'' parametros: parametros pregunta: pregunta para: investigador'.

HalleyInvestigator class compile: 'consultarPuertaPara: investigador
    | puerta hora parametros pregunta |
    puerta := self pedirTexto: ''¿Qué puerta quieres revisar? (ej. P8)''.
    hora := self pedirTexto: ''¿A qué hora? (14/06/2041, UTC, HH:MM)''.

    parametros := Dictionary new.
    parametros at: ''door_id'' put: puerta.
    parametros at: ''timestamp_epoch'' put: (self marcaDeTiempo: hora).
    pregunta := ''¿Se podía abrir la puerta '', puerta, '' a las '', hora, ''?''.

    self hacerPreguntaTipo: ''door_access_assessment'' parametros: parametros pregunta: pregunta para: investigador'.

"========================================================================"
"RESTO DE OPCIONES DEL MENU"

HalleyInvestigator class compile: 'suscribirLecturasPara: investigador
    | opcion tipo |
    opcion := self pedirNumero: ''¿De qué lecturas quieres recibir avisos?
1. Todas
2. Tarjetas
3. Presencia
4. Temperatura''.

    tipo := ''todos''.
    opcion = 2 ifTrue: [ tipo := ''card_read'' ].
    opcion = 3 ifTrue: [ tipo := ''presence_reading'' ].
    opcion = 4 ifTrue: [ tipo := ''temperature_reading'' ].
    ((opcion < 1) or: [ opcion > 4 ]) ifTrue: [
        self error: ''Elige una de las cuatro opciones de lecturas.''
    ].

    investigador
        subscribeToLiveEventsMatching: [ :evento |
            (tipo = ''todos'') or: [ (evento at: ''event_type'') = tipo ]
        ]
        do: [ :evento |
            investigador registrarAviso: (''Llegó una nueva lectura de Java (tipo: '', (evento at: ''event_type''),
                '', registro: '', (evento at: ''event_id''), '')'')
        ].

    investigador escuchaActiva ifFalse: [
        investigador watchNewLiveEvidenceEvery: 1000
    ].
    UIManager default inform: ''Ya se empezaron a revisar las lecturas de Java. Si llega una de las que elegiste, te aparecerá un aviso en Transcript y en la opción 9.'''.

HalleyInvestigator class compile: 'suscribirEvidenciaPara: investigador
    | identificador |
    identificador := self pedirTexto: ''¿Qué evidencia quieres seguir? Escribe su ID (ej. estacion.csv#2)''.

    investigador
        subscribeToEvidenceMatching: [ :id | id = identificador ]
        do: [ :respuesta |
            investigador registrarAviso: (''Una respuesta de Prolog incluyó la evidencia '', identificador)
        ].

    UIManager default inform: ''Ya se guardó esa evidencia. Si aparece en una respuesta de Prolog, te llegará un aviso.'''.

HalleyInvestigator class compile: 'mostrarAvisosDe: investigador
    | lista texto |
    lista := investigador avisos.
    lista isEmpty ifTrue: [
        ^ UIManager default inform: ''Todavía no se ha guardado ningún aviso.''
    ].

    texto := investigador join: lista separatedBy: String cr.
    UIManager default inform: texto'.

HalleyInvestigator class compile: 'cancelarSuscripcionesPara: investigador
    investigador cancelarSuscripciones.
    UIManager default inform: ''Ya se dejaron de revisar las lecturas de Java y se quitaron todas las suscripciones.'''.

HalleyInvestigator class compile: 'guardarInformeConCronologiaPara: investigador
    | ruta cronologia archivo |

    ruta := self pedirTexto: ''Ruta completa del archivo de cronologia (report.md)''.
    cronologia := ruta asFileReference.
    cronologia exists ifFalse: [ self error: ''No se encontro el archivo de cronologia'' ].

    archivo := FileSystem disk workingDirectory /
        (''informe_'', investigador code, ''_'', UUID new asString, ''.txt'').

    investigador writeReportTo: archivo incorporatingTimelineFrom: cronologia.
    UIManager default inform: ''Informe guardado en: '', archivo fullName'.

HalleyInvestigator iniciarMenu.
