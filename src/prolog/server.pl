:- module(halley_server, [main/0]).

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_parameters)).
:- use_module(library(http/json)).
:- use_module(library(lists)).
:- use_module(library(process)).
:- use_module(halley7).
:- use_module(event_adapter).

:- dynamic case_snapshot/2.
:- dynamic current_version/1.
:- dynamic current_view/1.
:- dynamic storage_config/3.

:- http_handler(root(health), health_handler, []).
:- http_handler(root(v1/queries), query_handler, [method(post)]).

main :-
    current_prolog_flag(argv, Args),
    ( Args = [CasePath, PortText, DbPath, RecordScript | _]
    -> true
    ;  CasePath = 'data/live/case.json', PortText = '8081',
       DbPath = 'data/halley7.sqlite',
       RecordScript = 'scripts/record_query.py'
    ),
    ( getenv('HALLEY_PYTHON', PythonExe) -> true ; PythonExe = 'python' ),
    atom_number(PortText, Port),
    retractall(storage_config(_, _, _)),
    assertz(storage_config(DbPath, PythonExe, RecordScript)),
    load_snapshot(CasePath),
    http_server(http_dispatch, [port(localhost:Port), workers(12)]),
    format('Halley Prolog query service listening on http://localhost:~d~n', [Port]),
    thread_get_message(_).

load_snapshot(Path) :-
    setup_call_cleanup(open(Path, read, Stream, [encoding(utf8)]),
        json_read_dict(Stream, Dict), close(Stream)),
    dict_to_case(Dict, case(CaseId, Facts)),
    get_dict(dataset_version, Dict, Version0), text_atom(Version0, Version),
    ( get_dict(evidence_view, Dict, View0) -> text_atom(View0, View) ; View = original ),
    ( memberchk(View, [original, corrected]) -> true
    ; throw(error(domain_error(evidence_view, View), load_snapshot/1)) ),
    with_mutex(halley_snapshot,
        ( retractall(case_snapshot(_, _)),
          retractall(current_version(_)),
          retractall(current_view(_)),
          assertz(case_snapshot(CaseId, Facts)),
          assertz(current_version(Version)),
          assertz(current_view(View)) )).

health_handler(_Request) :-
    current_version(Version),
    reply_json_dict(_{status:ok, dataset_version:Version}).

query_handler(Request) :-
    catch(http_read_json_dict(Request, Body), Error,
        (message_to_string(Error, Message), reply_json_dict(_{code:invalid_json,message:Message}, [status(400)]), Body = bad_json)),
    ( Body == bad_json -> true
    ; catch(run_request(Body, Response), QueryError,
        (message_to_string(QueryError, QueryMessage), Response = error(QueryMessage))),
      ( Response = error(QueryMessage)
      -> reply_json_dict(_{code:invalid_query,message:QueryMessage}, [status(422)])
      ;  catch(persist_query(Body, Response), PersistError,
             ( message_to_string(PersistError, PersistMessage),
               reply_json_dict(_{code:persistence_failed,message:PersistMessage}, [status(503)])
             )),
         ( var(PersistError) -> reply_json_dict(Response) ; true )
      )
    ).

run_request(Body, Response) :-
    case_snapshot(CaseId, KB),
    current_version(Version),
    current_view(View),
    ( get_dict(evidence_view, Body, RequestedView0)
    -> text_atom(RequestedView0, RequestedView),
       (RequestedView == View -> true
       ; throw(error(permission_error(query, evidence_view, RequestedView), run_request/2)))
    ;  true
    ),
    get_dict(query_id, Body, QueryId0), text_atom(QueryId0, QueryId),
    get_dict(query_type, Body, Type0), text_atom(Type0, Type),
    get_dict(params, Body, Params),
    run_query(Type, KB, Params, Status, Answer),
    Answer = answer(Status, Summary0, Evidence0, Assumptions0),
    text_string(Summary0, Summary), maplist(text_string, Evidence0, Evidence), maplist(text_string, Assumptions0, Assumptions),
    certainty(Status, Certainty),
    current_time_iso(Now),
    Response = _{query_id:QueryId,case_id:CaseId,query_type:Type,status:Status,
        result:Summary,summary:Summary,certainty:Certainty,evidence_ids:Evidence,
        assumptions:Assumptions,dataset_version:Version,evidence_view:View,requested_at_utc:Now}.

persist_query(Request, Response) :-
    storage_config(DbPath, PythonExe, ScriptPath),
    ( exists_file(PythonExe) -> Program = PythonExe ; Program = path(PythonExe) ),
    process_create(Program, [ScriptPath, '--db', DbPath],
        [stdin(pipe(In)), stdout(pipe(Out)), stderr(pipe(Err)), process(Pid)]),
    setup_call_cleanup(
        true,
        ( set_stream(In, encoding(utf8)),
          json_write_dict(In, _{request:Request, response:Response}, [width(0)]), nl(In), close(In),
          read_string(Out, _, Output), close(Out),
          read_string(Err, _, ErrorOutput), close(Err),
          process_wait(Pid, Exit),
          ( Exit = exit(0) -> true
          ; throw(error(persistence_error(Exit, Output, ErrorOutput), persist_query/2)) )
        ),
        ( catch(close(In), _, true), catch(close(Out), _, true), catch(close(Err), _, true) )).

run_query(route_feasible, KB, Params, Status, Answer) :-
    param_text(Params, from, From), param_text(Params, to, To), param_integer(Params, available_minutes, Minutes),
    route_feasible(KB, From, To, Minutes, Status, Answer), !.
run_query(where_person, KB, Params, Status, Answer) :-
    param_text(Params, person_id, Person), param_integer(Params, timestamp_epoch, Time), param_integer_default(Params, tolerance_seconds, 0, Tolerance),
    where_person(KB, Person, Time, Tolerance, Answer), answer_status(Answer, Status), !.
run_query(person_at, KB, Params, Status, Answer) :-
    param_text(Params, person_id, Person), param_text(Params, module_id, Module),
    param_integer(Params, timestamp_epoch, Time), param_integer_default(Params, tolerance_seconds, 0, Tolerance),
    person_at(KB, Person, Module, Time, Tolerance, Answer), answer_status(Answer, Status), !.
run_query(who_could_be_in_module, KB, Params, Status, Answer) :-
    param_text(Params, module_id, Module), param_integer(Params, from_epoch, From), param_integer(Params, to_epoch, To),
    who_could_be_in_module(KB, Module, From, To, Answer), answer_status(Answer, Status), !.
run_query(card_use_assessment, KB, Params, Status, Answer) :-
    param_text(Params, person_id, Person), param_text(Params, card_id, Card), param_text(Params, module_id, Module),
    param_integer(Params, timestamp_epoch, Time),
    card_use_assessment(KB, Person, Card, Module, Time, Answer), answer_status(Answer, Status), !.
run_query(door_access_assessment, KB, Params, Status, Answer) :-
    param_text(Params, door_id, Door), param_integer(Params, timestamp_epoch, Time),
    door_access_assessment(KB, Door, Time, Answer), answer_status(Answer, Status), !.
run_query(Type, _KB, _Params, _Status, _) :-
    throw(error(domain_error(query_type, Type), run_query/5)).

answer_status(answer(Status, _, _, _), Status).
certainty(possible, supported).
certainty(impossible, refuted).
certainty(unknown, insufficient_evidence).

param_text(Params, Key, Atom) :-
    get_dict(Key, Params, Value), text_atom(Value, Atom), Atom \== ''.
param_integer(Params, Key, Value) :-
    get_dict(Key, Params, Value), integer(Value).
param_integer_default(Params, Key, Default, Value) :-
    ( get_dict(Key, Params, Value0) -> integer(Value0), Value = Value0 ; Value = Default ).

text_atom(Value, Value) :- atom(Value), !.
text_atom(Value, Atom) :- string(Value), !, atom_string(Atom, Value).
text_atom(Value, _) :- throw(error(type_error(text, Value), halley_server)).
text_string(Value, Value) :- string(Value), !.
text_string(Value, String) :- atom(Value), !, atom_string(Value, String).

current_time_iso(ISO) :-
    get_time(Seconds), stamp_date_time(Seconds, date(Y,Mo,D,H,Mi,S,_,_,_), 'UTC'),
    format(string(ISO), '~|~`0t~d~4+-~|~`0t~d~2+-~|~`0t~d~2+T~|~`0t~d~2+:~|~`0t~d~2+:~|~`0t~2fZ', [Y,Mo,D,H,Mi,S]).

:- initialization(main, main).
