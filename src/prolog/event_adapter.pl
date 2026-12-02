:- module(event_adapter, [load_case_json/2, dict_to_case/2]).

:- use_module(library(http/json)).
:- use_module(library(lists)).
:- use_module(halley7, [normalize_module/2]).

/** <module> Adaptador del contrato normalizado de eventos

El archivo JSON contiene topología y eventos normalizados. Solo eventos con
validation_status="valid" y time_certainty="exact" participan en inferencias
temporales exactas. Todo registro original, incluso inválido/ambiguo, debe estar
guardado previamente en C5.
*/

load_case_json(Path, case(CaseId, Facts)) :-
    setup_call_cleanup(open(Path, read, Stream, [encoding(utf8)]),
        json_read_dict(Stream, Dict),
        close(Stream)),
    dict_to_case(Dict, case(CaseId, Facts)).

dict_to_case(Dict, case(CaseId, Facts)) :-
    get_dict(case_id, Dict, CaseId0), text_atom(CaseId0, CaseId),
    get_dict(topology_complete, Dict, TopologyComplete),
    bool_value(TopologyComplete, Complete),
    get_dict(modules, Dict, Modules0), maplist(module_fact, Modules0, ModuleFacts),
    optional_list(Dict, passages, Passages0), maplist(passage_fact, Passages0, PassageFacts),
    optional_list(Dict, doors, Doors0), maplist(door_facts, Doors0, DoorFactLists), append(DoorFactLists, DoorFacts),
    optional_list(Dict, card_holders, Holders0), maplist(holder_fact, Holders0, HolderFacts),
    optional_list(Dict, card_permissions, Permissions0), maplist(permission_fact, Permissions0, PermissionFacts),
    optional_list(Dict, power_cuts, Cuts0), maplist(power_cut_fact, Cuts0, CutFacts),
    optional_list(Dict, events, Events0), maplist(event_facts, Events0, EventFactLists), append(EventFactLists, EventFacts),
    optional_boolean(Dict, exclusive_location, ExclusiveLocation),
    optional_boolean(Dict, card_exclusive, CardExclusive),
    append([[topology_complete(Complete)], ModuleFacts, PassageFacts, DoorFacts,
            HolderFacts, PermissionFacts, CutFacts, EventFacts,
            [exclusive_location(ExclusiveLocation), card_exclusive(CardExclusive)]], Facts).

optional_list(Dict, Key, List) :- (get_dict(Key, Dict, List) -> true ; List = []).
optional_boolean(Dict, Key, Bool) :- (get_dict(Key, Dict, Value) -> bool_value(Value, Bool) ; Bool = false).
bool_value(true, true) :- !.
bool_value(false, false) :- !.
bool_value(Value, _) :- throw(error(type_error(boolean, Value), dict_to_case/2)).

module_fact(Value, module(Module)) :- normalize_module(Value, Module).
passage_fact(Dict, passage(From, To, Minutes, Evidence)) :-
    get_dict(from, Dict, From0), normalize_module(From0, From),
    get_dict(to, Dict, To0), normalize_module(To0, To),
    get_dict(minutes, Dict, Minutes), integer(Minutes), Minutes > 0,
    get_dict(evidence_id, Dict, Evidence0), text_atom(Evidence0, Evidence).

door_facts(Dict, Facts) :-
    get_dict(id, Dict, Door0), text_atom(Door0, Door),
    get_dict(type, Dict, Type0), text_atom(Type0, Type),
    get_dict(reader, Dict, Reader0), text_atom(Reader0, Reader),
    get_dict(internal, Dict, Internal), bool_value(Internal, IsInternal),
    get_dict(evidence_id, Dict, Ev0), text_atom(Ev0, Evidence),
    Base = [door(Door, Type, Reader, IsInternal, Evidence)],
    ( get_dict(emergency_lever, Dict, true)
    -> append(Base, [emergency_lever(Door, Evidence)], Facts)
    ;  Facts = Base
    ).

holder_fact(Dict, card_holder(Card, Person, Evidence)) :-
    get_dict(card_id, Dict, Card0), text_atom(Card0, Card),
    get_dict(person_id, Dict, Person0), text_atom(Person0, Person),
    get_dict(evidence_id, Dict, Ev0), text_atom(Ev0, Evidence).

permission_fact(Dict, card_permission(Card, Module, From, To, Evidence)) :-
    get_dict(card_id, Dict, Card0), text_atom(Card0, Card),
    get_dict(module_id, Dict, Module0), normalize_module(Module0, Module),
    get_dict(from_epoch, Dict, From), get_dict(to_epoch, Dict, To),
    get_dict(evidence_id, Dict, Ev0), text_atom(Ev0, Evidence).

power_cut_fact(Dict, power_cut(From, To, Evidence)) :-
    get_dict(from_epoch, Dict, From), get_dict(to_epoch, Dict, To),
    get_dict(evidence_id, Dict, Ev0), text_atom(Ev0, Evidence).

event_facts(Dict, Facts) :-
    ( get_dict(validation_status, Dict, Validation0), text_atom(Validation0, valid),
      get_dict(time_certainty, Dict, Certainty0), text_atom(Certainty0, exact),
      get_dict(id, Dict, Id0), text_atom(Id0, Id),
      get_dict(type, Dict, Type0), text_atom(Type0, Type),
      get_dict(timestamp_epoch, Dict, Timestamp), integer(Timestamp),
      get_dict(payload, Dict, Payload),
      event_fact(Type, Id, Timestamp, Payload, BuiltFacts)
    -> Facts = BuiltFacts
    ;  Facts = []
    ).

event_fact(person_observation, Id, Timestamp, Payload,
    [person_observation(Id, Person, Module, Timestamp)]) :-
    get_dict(person_id, Payload, Person0), text_atom(Person0, Person),
    get_dict(module_id, Payload, Module0), normalize_module(Module0, Module), !.
event_fact(card_access, Id, Timestamp, Payload,
    [card_access(Id, Card, Timestamp, Door, Module, Direction, Outcome)]) :-
    get_dict(card_id, Payload, Card0), text_atom(Card0, Card),
    get_dict(door_id, Payload, Door0), text_atom(Door0, Door),
    get_dict(module_id, Payload, Module0), normalize_module(Module0, Module),
    get_dict(direction, Payload, Direction0), text_atom(Direction0, DirectionAtom),
    downcase_atom(DirectionAtom, Direction),
    get_dict(access_result, Payload, Outcome0), text_atom(Outcome0, OutcomeAtom),
    downcase_atom(OutcomeAtom, Outcome), memberchk(Outcome, [granted,denied,unknown]), !.
event_fact(presence_count, Id, Timestamp, Payload,
    [presence_count(Id, Module, Timestamp, Count)]) :-
    get_dict(module_id, Payload, Module0), normalize_module(Module0, Module),
    get_dict(count, Payload, Count), integer(Count), !.
event_fact(_UnrecognizedType, _Id, _Timestamp, _Payload, []).

text_atom(Value, Atom) :- atom(Value), !, Atom = Value.
text_atom(Value, Atom) :- string(Value), !, atom_string(Atom, Value).
text_atom(Value, _) :- throw(error(type_error(text, Value), dict_to_case/2)).
