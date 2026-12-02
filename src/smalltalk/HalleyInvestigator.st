"Halley-7 C4 client installer for Pharo 14."

(Object << #HalleyInvestigator
    slots: { #code . #baseUrl . #liveBaseUrl . #questions . #answers . #subscriptions . #liveSubscriptions . #seenLiveEventIds . #watcher . #lock };
    package: 'Halley7') install.
!
HalleyInvestigator compile: 'initialize
	super initialize.
	baseUrl := ''http://127.0.0.1:8081''.
	liveBaseUrl := ''http://127.0.0.1:8082''.
	questions := OrderedCollection new.
	answers := OrderedCollection new.
	subscriptions := OrderedCollection new.
	liveSubscriptions := OrderedCollection new.
	seenLiveEventIds := Set new.
	lock := Semaphore forMutualExclusion'.
!
HalleyInvestigator compile: 'code: aString
	code := aString'.
!
HalleyInvestigator compile: 'baseUrl: aString
	baseUrl := aString'.
!
HalleyInvestigator compile: 'liveBaseUrl: aString
	liveBaseUrl := aString'.
!
HalleyInvestigator compile: 'code
	^ code'.
!
HalleyInvestigator compile: 'questions
	^ lock critical: [ questions copy ]'.
!
HalleyInvestigator compile: 'answers
	^ lock critical: [ answers copy ]'.
!
HalleyInvestigator compile: 'queryId
	^ ''Q-'', (UUID new asString)'.
!
HalleyInvestigator compile: 'askType: queryType params: parameters question: questionText
	| payload client response parsed record |
	payload := Dictionary new
		at: ''query_id'' put: self queryId;
		at: ''query_type'' put: queryType;
		at: ''question'' put: questionText;
		at: ''params'' put: parameters;
		yourself.
	client := ZnClient new.
	[
		response := client
			url: baseUrl, ''/v1/queries'';
			entity: (ZnEntity json: (STONJSON toString: payload));
			post;
			response.
		response isSuccess ifFalse: [
			self error: ''Prolog query service returned HTTP '', response code asString
		].
		parsed := STONJSON fromString: response contents.
		record := Dictionary new
			at: ''investigator'' put: code;
			at: ''question'' put: questionText;
			at: ''request'' put: payload;
			at: ''response'' put: parsed;
			yourself.
		lock critical: [
			questions add: questionText.
			answers add: record
		].
		self notifySubscribersFor: parsed.
		^ parsed
	] ensure: [ client close ]'.
!
HalleyInvestigator compile: 'askType: queryType params: parameters question: questionText whenComplete: aBlock
	^ [ | result |
		result := self askType: queryType params: parameters question: questionText.
		aBlock value: result
	] forkAt: Processor userBackgroundPriority'.
!
HalleyInvestigator compile: 'subscribeToEvidenceMatching: aBlock do: notificationBlock
	lock critical: [
		subscriptions add: (Array with: aBlock with: notificationBlock)
	]'.
!
HalleyInvestigator compile: 'notifySubscribersFor: aResponse
	| evidence snapshot |
	evidence := aResponse at: ''evidence_ids'' ifAbsent: [ #() ].
	snapshot := lock critical: [ subscriptions copy ].
	snapshot do: [ :subscription |
		(evidence anySatisfy: [ :evidenceId | subscription first value: evidenceId ])
			ifTrue: [ subscription second value: aResponse ]
	]'.
!
HalleyInvestigator compile: 'subscribeToLiveEventsMatching: aBlock do: notificationBlock
	lock critical: [ liveSubscriptions add: (Array with: aBlock with: notificationBlock) ]'.
!
HalleyInvestigator compile: 'pollNewLiveEvidence
	| client response events newEvents |
	client := ZnClient new.
	[
		response := client
			url: liveBaseUrl, ''/v1/events'';
			get;
			response.
		response isSuccess ifFalse: [ self error: ''El receptor Java no respondió correctamente.'' ].
		events := STONJSON fromString: response contents.
		newEvents := OrderedCollection new.
		events do: [ :event |
			| isNew |
			isNew := lock critical: [
				| eventId |
				eventId := event at: ''event_id''.
				(seenLiveEventIds includes: eventId)
					ifTrue: [ false ]
					ifFalse: [ seenLiveEventIds add: eventId. true ]
			].
			isNew ifTrue: [ newEvents add: event ]
		].
		newEvents do: [ :event | self notifyLiveSubscribersFor: event ].
		^ newEvents size
	] ensure: [ client close ]'.
!
HalleyInvestigator compile: 'notifyLiveSubscribersFor: anEvent
	| snapshot |
	snapshot := lock critical: [ liveSubscriptions copy ].
	snapshot do: [ :subscription |
		(subscription first value: anEvent) ifTrue: [ subscription second value: anEvent ]
	]'.
!
HalleyInvestigator compile: 'watchNewLiveEvidenceEvery: milliseconds
	watcher ifNotNil: [ self error: ''Ya existe un proceso de escucha.'' ].
	watcher := [
		[ true ] whileTrue: [
			[ self pollNewLiveEvidence ] on: Error do: [ :error |
				Transcript show: ''No se pudo revisar evidencia nueva: '', error messageText; cr
			].
			(Delay forMilliseconds: milliseconds) wait
		]
	] forkAt: Processor userBackgroundPriority'.
!
HalleyInvestigator compile: 'stopWatchingLiveEvidence
	watcher ifNotNil: [ watcher terminate. watcher := nil ]'.
!
HalleyInvestigator compile: 'join: aCollection separatedBy: separator
	| first |
	first := true.
	^ String streamContents: [ :stream |
		aCollection do: [ :each |
			first ifFalse: [ stream nextPutAll: separator ].
			stream nextPutAll: each asString.
			first := false
		]
	]' .
!
HalleyInvestigator compile: 'writeReportTo: aFileReference
	| snapshot |
	snapshot := self answers.
	aFileReference writeStreamDo: [ :stream |
		stream nextPutAll: ''INFORME DE CONSULTAS HALLEY-7''; cr; cr.
		snapshot do: [ :record |
			| result |
			result := record at: ''response''.
			stream nextPutAll: ''Investigador: '', (record at: ''investigator''); cr.
			stream nextPutAll: ''Pregunta: '', (record at: ''question''); cr.
			stream nextPutAll: ''Resultado: '', (result at: ''result''); cr.
			stream nextPutAll: ''Estado: '', (result at: ''status''); cr.
			stream nextPutAll: ''Certeza: '', (result at: ''certainty''); cr.
			stream nextPutAll: ''Versión: '', (result at: ''dataset_version''); cr.
			stream nextPutAll: ''Evidencias: '', (self join: (result at: ''evidence_ids'') separatedBy: '', ''); cr.
			stream nextPutAll: ''Supuestos: '', (self join: (result at: ''assumptions'') separatedBy: '', ''); cr; cr
		]
	].
	^ aFileReference'.
!
HalleyInvestigator compile: 'writeReportTo: aFileReference incorporatingTimelineFrom: timelineFileReference
	| timeline |
	timeline := timelineFileReference readStreamDo: [ :stream | stream contents ].
	aFileReference writeStreamDo: [ :stream |
		stream nextPutAll: timeline; cr; cr.
		stream nextPutAll: ''CONSULTAS DE INVESTIGADORES''; cr; cr.
		self writeQueryRecordsOn: stream
	].
	^ aFileReference'.
!
HalleyInvestigator compile: 'writeQueryRecordsOn: stream
	self answers do: [ :record |
		| result |
		result := record at: ''response''.
		stream nextPutAll: ''Investigador: '', (record at: ''investigator''); cr.
		stream nextPutAll: ''Pregunta: '', (record at: ''question''); cr.
		stream nextPutAll: ''Resultado: '', (result at: ''result''); cr.
		stream nextPutAll: ''Estado: '', (result at: ''status''); cr.
		stream nextPutAll: ''Certeza: '', (result at: ''certainty''); cr.
		stream nextPutAll: ''Versión: '', (result at: ''dataset_version''); cr.
		stream nextPutAll: ''Evidencias: '', (self join: (result at: ''evidence_ids'') separatedBy: '', ''); cr.
		stream nextPutAll: ''Supuestos: '', (self join: (result at: ''assumptions'') separatedBy: '', ''); cr; cr
	]'.
!
HalleyInvestigator class compile: 'concurrentRouteDemonstration
	^ self concurrentRouteDemonstrationAt: ''http://127.0.0.1:8081'''.
!
HalleyInvestigator class compile: 'concurrentRouteDemonstrationAt: queryBaseUrl
	| first second done results |
	first := self new code: ''INV-001''; baseUrl: queryBaseUrl; yourself.
	second := self new code: ''INV-002''; baseUrl: queryBaseUrl; yourself.
	done := Semaphore new.
	results := Array new: 2.
	[ results at: 1 put: (first
		askType: ''route_feasible''
		params: (Dictionary newFrom: { ''from'' -> ''COM''. ''to'' -> ''LAB-B''. ''available_minutes'' -> 6 })
		question: ''¿Es posible llegar de COM a LAB-B en seis minutos?'') ] ensure: [ done signal ] fork.
	[ results at: 2 put: (second
		askType: ''route_feasible''
		params: (Dictionary newFrom: { ''from'' -> ''COM''. ''to'' -> ''LAB-B''. ''available_minutes'' -> 6 })
		question: ''¿Es posible llegar de COM a LAB-B en seis minutos?'') ] ensure: [ done signal ] fork.
	done wait.
	done wait.
	^ { first. second. results }'.
!
