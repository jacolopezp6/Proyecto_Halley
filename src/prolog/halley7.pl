:- module(halley7,
    [ normalize_module/2,
      who_could_be_in_module/5,
      person_at/6,
      where_person/5,
      route_feasible/6,
      shortest_route/6,
      card_use_assessment/6,
      door_access_assessment/4,
      answer_json_dict/3
    ]).

/** <module> Motor lógico forense HALLEY-7 (C2)

El conocimiento del caso se recibe como una lista inmutable de hechos. Cada consulta
usa su propia lista/snapshot; no se emplean assert/retract globales para los datos.
La respuesta estándar es answer(Status, Summary, EvidenceIds, Assumptions), con
Status en {possible, impossible, unknown}.
*/

:- use_module(library(lists)).

%! normalize_module(+Input, -Canonical) is det.
%  Unifica variantes como LAB_B y LAB-B sin perder el valor original almacenado.
normalize_module(Input, Canonical) :-
    input_atom(Input, Atom0),
    normalize_space(atom(Atom1), Atom0),
    downcase_atom(Atom1, Lower),
    atom_chars(Lower, Chars0),
    maplist(separator_to_underscore, Chars0, Chars),
    atom_chars(Underscored, Chars),
    atomic_list_concat(Parts, '_', Underscored),
    atomic_list_concat(Parts, '-', Canonical).

input_atom(Value, Value) :- atom(Value), !.
input_atom(Value, Atom) :- string(Value), !, atom_string(Atom, Value).
input_atom(Value, _) :-
    throw(error(type_error(atom_or_string, Value), normalize_module/2)).

separator_to_underscore('-', '_') :- !.
separator_to_underscore(Char, Char).

valid_interval(From, To) :- integer(From), integer(To), From =< To.
in_interval(From, To, Time) :- integer(Time), Time >= From, Time =< To.

known_module(KB, Module) :- memberchk(module(Module), KB), !.
known_module(KB, Module) :-
    member(passage(A, B, _, _), KB),
    (A == Module ; B == Module), !.

%! who_could_be_in_module(+KB,+Module,+From,+To,-Answer) is det.
%  Solo utiliza observaciones individuales explícitas y accesos de tarjeta asociados
%  a un titular. Los hechos presence_count/4 jamás producen identidades.
who_could_be_in_module(KB, Module0, From, To, Answer) :-
    normalize_module(Module0, Module),
    ( valid_interval(From, To)
    -> findall(Person-Evidence,
               supported_person_in_module(KB, Person, Module, From, To, Evidence),
               Raw),
       sort(Raw, Unique),
       pairs_to_people_evidence(Unique, People, EvidenceIds),
       ( People \= []
       -> format(string(Summary),
                 'Hay evidencia individual compatible con presencia en ~w durante el intervalo.',
                 [Module]),
          candidate_assumptions(KB, Module, From, To, Assumptions),
          Answer = answer(possible, Summary, EvidenceIds, Assumptions)
       ;  Answer = answer(unknown,
              'No hay evidencia individual suficiente para identificar quién estuvo en ese módulo. Un conteo de presencia no identifica personas.',
              [], [no_individual_identification, presence_count_is_aggregate])
       )
    ;  Answer = answer(unknown, 'El intervalo temporal es inválido.', [], [invalid_interval])
    ).


candidate_assumptions(KB, Module, From, To, [card_credential_does_not_identify_actual_actor]) :-
    member(card_access(_Ev, _Card, Time, _Door, Module0, enter, granted), KB),
    normalize_module(Module0, Module),
    in_interval(From, To, Time), !.
candidate_assumptions(_KB, _Module, _From, _To, []).

supported_person_in_module(KB, Person, Module, From, To, Evidence) :-
    member(person_observation(Evidence, Person, ObservedModule, Time), KB),
    normalize_module(ObservedModule, Canonical),
    Canonical == Module,
    in_interval(From, To, Time).
supported_person_in_module(KB, Person, Module, From, To, Evidence) :-
    member(card_access(Evidence, Card, Time, _Door, ObservedModule, enter, granted), KB),
    in_interval(From, To, Time),
    normalize_module(ObservedModule, Canonical),
    Canonical == Module,
    member(card_holder(Card, Person, _HolderEvidence), KB).

pairs_to_people_evidence(Pairs, People, EvidenceIds) :-
    findall(Person, member(Person-_, Pairs), People0),
    sort(People0, People),
    findall(Evidence, member(_-Evidence, Pairs), Evidence0),
    sort(Evidence0, EvidenceIds).

%! person_at(+KB,+Person,+Module,+Timestamp,+Tolerance,-Answer) is det.
%  Evalúa evidencia explícita. Solo concluye impossible cuando el conjunto declara
%  exclusividad de ubicación y existe una observación individual contraria.
person_at(KB, Person, Module0, Timestamp, Tolerance, Answer) :-
    normalize_module(Module0, Module),
    ( integer(Timestamp), integer(Tolerance), Tolerance >= 0
    -> Low is Timestamp - Tolerance,
       High is Timestamp + Tolerance,
       findall(Ev,
           ( member(person_observation(Ev, Person, M0, T), KB),
             normalize_module(M0, M), M == Module,
             in_interval(Low, High, T)), Supports0),
       findall(Ev,
           ( member(person_observation(Ev, Person, Other0, T), KB),
             normalize_module(Other0, Other), Other \== Module,
             in_interval(Low, High, T)), Contradictions0),
       sort(Supports0, Supports),
       sort(Contradictions0, Contradictions),
       person_at_result(KB, Supports, Contradictions, Answer)
    ;  Answer = answer(unknown, 'La marca temporal o la tolerancia no es válida.', [], [invalid_time_or_tolerance])
    ).

person_at_result(_KB, Supports, Contradictions,
    answer(unknown, 'Existe evidencia individual a favor y en contra; el resultado queda en conflicto y requiere revisión.', Evidence,
           [conflicting_individual_observations])) :-
    Supports = [_|_], Contradictions = [_|_], !,
    append(Supports, Contradictions, All), sort(All, Evidence).
person_at_result(_KB, Supports, [],
    answer(possible, 'Existe una observación individual compatible con la ubicación consultada.', Supports, [])) :-
    Supports = [_|_], !.
person_at_result(KB, [], Contradictions,
    answer(impossible, 'Una observación individual incompatible descarta la ubicación bajo la regla de exclusividad declarada.', Contradictions, [])) :-
    Contradictions = [_|_],
    memberchk(exclusive_location(true), KB), !.
person_at_result(_KB, [], Contradictions,
    answer(unknown, 'Hay observación en otro módulo, pero no se declaró exclusividad suficiente para descartar la ubicación consultada.', Contradictions, [exclusive_location_not_established])) :-
    Contradictions = [_|_], !.
person_at_result(_KB, [], [],
    answer(unknown, 'No existe observación individual suficiente para demostrar o descartar esta ubicación.', [], [insufficient_evidence])).

%! where_person(+KB,+Person,+Timestamp,+Tolerance,-Answer) is det.
where_person(KB, Person, Timestamp, Tolerance, Answer) :-
    ( integer(Timestamp), integer(Tolerance), Tolerance >= 0
    -> Low is Timestamp - Tolerance,
       High is Timestamp + Tolerance,
       findall(Module-Ev,
           ( member(person_observation(Ev, Person, M0, T), KB),
             normalize_module(M0, Module), in_interval(Low, High, T)), Pairs0),
       sort(Pairs0, Pairs),
       findall(M, member(M-_, Pairs), Modules0), sort(Modules0, Modules),
       findall(E, member(_-E, Pairs), E0), sort(E0, Evidence),
       where_person_result(Modules, Evidence, Answer)
    ;  Answer = answer(unknown, 'La marca temporal o la tolerancia no es válida.', [], [invalid_time_or_tolerance])
    ).

where_person_result([Module], Evidence,
    answer(possible, Summary, Evidence, [])) :-
    format(string(Summary), 'La observación individual ubica a la persona en ~w.', [Module]), !.
where_person_result([_|_], Evidence,
    answer(unknown, 'Hay observaciones en más de un módulo dentro de la tolerancia; no se fuerza una ubicación única.', Evidence,
           [conflicting_locations])) :- !.
where_person_result([], [],
    answer(unknown, 'No hay observación individual para esa persona y hora. Los conteos agregados no permiten identificarla.', [],
           [insufficient_evidence, presence_count_is_aggregate])) :- !.

%! shortest_route(+KB,+From,+To,-Minutes,-Path,-EvidenceIds) is semidet.
%  Busca rutas simples: la lista de visitados evita ciclos infinitos.
shortest_route(KB, From0, To0, Minutes, Path, EvidenceIds) :-
    normalize_module(From0, From),
    normalize_module(To0, To),
    known_module(KB, From), known_module(KB, To),
    findall(Cost-Route-Evidence,
        simple_path(KB, From, To, [From], Route, Cost, Evidence),
        Paths),
    Paths \= [],
    keysort(Paths, [Minutes-Path-EvidenceIds|_]).

simple_path(_KB, Current, Goal, _Visited, [Goal], 0, []) :-
    Current == Goal, !.
simple_path(KB, Current, Goal, Visited, [Current|Rest], Cost, [Evidence|EvidenceRest]) :-
    adjacent(KB, Current, Next, Minutes, Evidence),
    \+ memberchk(Next, Visited),
    simple_path(KB, Next, Goal, [Next|Visited], Rest, Remaining, EvidenceRest),
    Cost is Minutes + Remaining.

adjacent(KB, A, B, Minutes, Evidence) :-
    member(passage(A, B, Minutes, Evidence), KB).
adjacent(KB, A, B, Minutes, Evidence) :-
    member(passage(B, A, Minutes, Evidence), KB).

%! route_feasible(+KB,+From,+To,+AvailableMinutes,-Status,-Answer) is det.
route_feasible(KB, From0, To0, AvailableMinutes, Status, Answer) :-
    normalize_module(From0, From), normalize_module(To0, To),
    ( integer(AvailableMinutes), AvailableMinutes >= 0,
      known_module(KB, From), known_module(KB, To)
    -> ( shortest_route(KB, From, To, Required, Path, Evidence)
       -> ( Required =< AvailableMinutes
          -> format(string(Summary), 'La ruta ~w requiere ~d minuto(s), dentro de los ~d disponibles.', [Path, Required, AvailableMinutes]),
             Status = possible,
             Answer = answer(possible, Summary, Evidence, [two_minutes_per_passage_is_a_case_rule])
          ;  memberchk(topology_complete(true), KB)
          -> format(string(Summary), 'La ruta mínima conocida requiere ~d minuto(s), pero solo hay ~d disponibles.', [Required, AvailableMinutes]),
             Status = impossible,
             Answer = answer(impossible, Summary, Evidence, [two_minutes_per_passage_is_a_case_rule, topology_declared_complete])
          ;  Status = unknown,
             Answer = answer(unknown, 'La ruta conocida excede el tiempo, pero la topología no está declarada completa; no se puede descartar otra ruta.', Evidence, [incomplete_topology])
          )
       ;  ( memberchk(topology_complete(true), KB)
          -> Status = impossible,
             Answer = answer(impossible, 'No existe conexión entre los módulos en la topología completa registrada.', [], [topology_declared_complete])
          ;  Status = unknown,
             Answer = answer(unknown, 'No se encontró ruta en la topología disponible, pero esta no está declarada completa.', [], [incomplete_topology])
          )
       )
    ; Status = unknown,
      Answer = answer(unknown, 'Tiempo disponible inválido o módulo no reconocido.', [], [invalid_route_arguments])
    ).

%! card_use_assessment(+KB,+Person,+Card,+Module,+Timestamp,-Answer) is det.
card_use_assessment(KB, Person, Card, Module0, Timestamp, Answer) :-
    normalize_module(Module0, Module),
    ( member(card_denied(Card, Person, Module, From, To, DenialEvidence), KB),
      in_interval(From, To, Timestamp)
    -> Answer = answer(impossible, 'Existe una denegación explícita de uso para esta persona, tarjeta y módulo.', [DenialEvidence], [])
    ;  member(card_holder(Card, Person, HolderEvidence), KB),
       member(card_permission(Card, Module, From, To, PermissionEvidence), KB),
       in_interval(From, To, Timestamp)
    -> Answer = answer(possible, 'La tarjeta está asociada a la persona y existe permiso vigente para el módulo consultado.', [HolderEvidence, PermissionEvidence], [])
    ;  member(card_holder(Card, OtherPerson, HolderEvidence), KB),
       OtherPerson \== Person,
       memberchk(card_exclusive(true), KB)
    -> Answer = answer(impossible, 'La tarjeta está asignada exclusivamente a otra persona.', [HolderEvidence], [exclusive_card_assignment])
    ;  Answer = answer(unknown, 'No hay evidencia suficiente de titularidad y permiso vigente. La ausencia de un registro no demuestra por sí sola una denegación.', [], [permission_not_proven])
    ).

%! door_access_assessment(+KB,+Door,+Timestamp,-Answer) is det.
%  No atribuye identidad a un paso durante un apagón ni ante una puerta sin lector.
door_access_assessment(KB, Door, Timestamp, Answer) :-
    ( member(door(Door, emergency, _Reader, _Internal, DoorEvidence), KB),
      member(emergency_lever(Door, LeverEvidence), KB)
    -> Answer = answer(possible, 'La puerta dispone de palanca de emergencia: puede abrirse sin tarjeta y sin generar registro de lector.', [DoorEvidence, LeverEvidence], [actor_not_identified])
    ;  member(door(Door, _Type, _Reader, true, DoorEvidence), KB),
       member(power_cut(From, To, PowerEvidence), KB),
       in_interval(From, To, Timestamp)
    -> Answer = answer(possible, 'Durante el corte, las puertas internas se desbloquean por seguridad; esta regla no identifica quién las cruzó.', [DoorEvidence, PowerEvidence], [actor_not_identified, blackout_safety_unlock])
    ;  member(door(Door, _Type, no_reader, _Internal, DoorEvidence), KB)
    -> Answer = answer(unknown, 'La puerta no tiene lector: no existe trazabilidad por tarjeta para determinar quién la cruzó.', [DoorEvidence], [no_reader_no_card_trace])
    ;  member(door(Door, _Type, reader, _Internal, DoorEvidence), KB),
       member(power_cut(From, To, PowerEvidence), KB),
       in_interval(From, To, Timestamp)
    -> Answer = answer(unknown, 'El lector no registra durante el apagón; no se infiere un acceso a partir de la ausencia de eventos.', [DoorEvidence, PowerEvidence], [reader_disabled_during_blackout])
    ;  member(door(Door, _Type, reader, _Internal, DoorEvidence), KB)
    -> Answer = answer(unknown, 'La puerta tiene lector, pero esta consulta no contiene un evento de acceso verificable para la hora indicada.', [DoorEvidence], [access_event_required])
    ;  Answer = answer(unknown, 'No hay definición suficiente para esta puerta.', [], [door_not_configured])
    ).

%! answer_json_dict(+Answer,+EvidenceVersion,-Dict) is det.
answer_json_dict(answer(Status, Summary, EvidenceIds, Assumptions), EvidenceVersion,
    _{status:Status, summary:Summary, evidence_ids:EvidenceIds,
      evidence_version:EvidenceVersion, assumptions:Assumptions}).
