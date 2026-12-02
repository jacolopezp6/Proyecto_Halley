:- module(persistence_odbc,
    [ connect_db/2,
      disconnect_db/1,
      initialize_case/5,
      create_evidence_version/6,
      record_audit_event/8,
      link_evidence_to_version/5,
      version_evidence/5,
      store_source/7,
      store_original_record/7,
      store_normalized_event/10,
      store_anomaly/8,
      verify_original_record/3,
      append_correction/11,
      store_forensic_query/11,
      link_query_evidence/5
    ]).

:- use_module(library(odbc)).
:- use_module(library(crypto)).
:- use_module(library(lists)).

/** <module> Persistencia forense C5

Conector ODBC de bajo nivel. La conexión se pasa explícitamente: no existe una
conexión global mutable compartida por consultas concurrentes. Parámetros SQL
son siempre enlazados con `?`; no se interpolan valores del usuario en SQL.
*/

connect_db(DSN, Connection) :-
    odbc_connect(DSN, Connection, [encoding(utf8), auto_commit(true)]),
    catch(( odbc_query(Connection, 'PRAGMA foreign_keys = ON'),
            odbc_query(Connection, 'PRAGMA busy_timeout = 5000') ),
          Error,
          ( odbc_disconnect(Connection), throw(Error) )).

disconnect_db(Connection) :- odbc_disconnect(Connection).


%! initialize_case(+Conn,+CaseId,+Title,+CreatedAt,-InitialVersionId).
initialize_case(C, CaseId, Title, CreatedAt, InitialVersionId) :-
    with_transaction(C,
      ( execute_update(C,
          'INSERT INTO forensic_case(case_id,title,created_at_utc) VALUES(?,?,?)',
          [CaseId, Title, CreatedAt]),
        execute_update(C,
          'INSERT INTO evidence_version(case_id,parent_version_id,created_at_utc,change_summary) VALUES(?,NULL,?,?)',
          [CaseId, CreatedAt, 'Versión inicial de evidencia']),
        last_insert_id(C, InitialVersionId) )).

%! create_evidence_version(+Conn,+CaseId,+ParentVersionId,+CreatedAt,+Summary,-VersionId).
create_evidence_version(C, CaseId, ParentVersionId, CreatedAt, Summary, VersionId) :-
    with_transaction(C,
      ( execute_update(C,
          'INSERT INTO evidence_version(case_id,parent_version_id,created_at_utc,change_summary) VALUES(?,?,?,?)',
          [CaseId, ParentVersionId, CreatedAt, Summary]),
        last_insert_id(C, VersionId),
        execute_update(C,
          'INSERT INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) SELECT ?,evidence_type,evidence_id,evidence_view FROM version_evidence WHERE evidence_version_id = ?',
          [VersionId, ParentVersionId]) )).

%! link_evidence_to_version(+Conn,+VersionId,+EvidenceType,+EvidenceId,+View).
link_evidence_to_version(C, VersionId, EvidenceType, EvidenceId, View) :-
    execute_update(C,
      'INSERT INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) VALUES(?,?,?,?)',
      [VersionId, EvidenceType, EvidenceId, View]).

%! version_evidence(+Conn,+VersionId,-EvidenceType,-EvidenceId,-View) is nondet.
version_evidence(C, VersionId, EvidenceType, EvidenceId, View) :-
    odbc_query(C,
      'SELECT evidence_type,evidence_id,evidence_view FROM version_evidence WHERE evidence_version_id = ? ORDER BY version_evidence_id' - [VersionId],
      row(EvidenceType, EvidenceId, View), []).

%! record_audit_event(+Conn,+CaseId,+Actor,+Action,+TargetType,+TargetId,+OccurredAt,+DetailsJson).
record_audit_event(C, CaseId, Actor, Action, TargetType, TargetId, OccurredAt, DetailsJson) :-
    execute_update(C,
      'INSERT INTO audit_log(case_id,actor,action,target_type,target_id,occurred_at_utc,details_json) VALUES(?,?,?,?,?,?,?)',
      [CaseId, Actor, Action, TargetType, TargetId, OccurredAt, DetailsJson]).

execute_bound(Connection, SQL, Values, Row) :-
    length(Values, Count), length(Types, Count), maplist(=(default), Types),
    odbc_prepare(Connection, SQL, Types, Statement),
    setup_call_cleanup(true,
        odbc_execute(Statement, Values, Row),
        odbc_free_statement(Statement)).

execute_update(Connection, SQL, Values) :-
    execute_bound(Connection, SQL, Values, affected(_)).

last_insert_id(Connection, Id) :-
    odbc_query(Connection, 'SELECT last_insert_rowid()', row(Id), []).

%! store_source(+Conn,+CaseId,+FileName,+Format,+ContentHash,+TimeStandard,-SourceId).
store_source(C, CaseId, FileName, Format, ContentHash, TimeStandard, SourceId) :-
    execute_update(C,
      'INSERT INTO source_file(case_id,file_name,format,content_sha256,time_standard,ingested_at_utc) VALUES(?,?,?,?,?,CURRENT_TIMESTAMP)',
      [CaseId, FileName, Format, ContentHash, TimeStandard]),
    last_insert_id(C, SourceId).

%! store_original_record(+Conn,+SourceId,+Ordinal,+RawText,+ReceivedAt,+MetadataJson,-OriginalId).
%  El hash se calcula sobre el contenido recibido; el trigger impide modificar o borrar.
store_original_record(C, SourceId, Ordinal, RawText, ReceivedAt, MetadataJson, OriginalId) :-
    crypto_data_hash(RawText, Hash, [algorithm(sha256)]),
    execute_update(C,
      'INSERT INTO original_record(source_id,record_ordinal,raw_content,sha256,received_at_utc,metadata_json) VALUES(?,?,?,?,?,?)',
      [SourceId, Ordinal, RawText, Hash, ReceivedAt, MetadataJson]),
    last_insert_id(C, OriginalId).

%! store_normalized_event(+Conn,+EventId,+OriginalId,+Type,+OccurredAt,+RawTime,+Certainty,+PayloadJson,+Status,-CreatedAt).
store_normalized_event(C, EventId, OriginalId, Type, OccurredAt, RawTime, Certainty, PayloadJson, Status, CreatedAt) :-
    execute_update(C,
      'INSERT INTO normalized_event(event_id,original_record_id,event_type,occurred_at_utc,raw_timestamp,time_certainty,payload_json,validation_status,created_at_utc) VALUES(?,?,?,?,?,?,?,?,?)',
      [EventId, OriginalId, Type, OccurredAt, RawTime, Certainty, PayloadJson, Status, CreatedAt]).

%! store_anomaly(+Conn,+OriginalId,+EventId,+Code,+Severity,+Description,+DetailsJson,+CreatedAt).
store_anomaly(C, OriginalId, EventId, Code, Severity, Description, DetailsJson, CreatedAt) :-
    execute_update(C,
      'INSERT INTO anomaly(original_record_id,event_id,code,severity,description,details_json,created_at_utc) VALUES(?,?,?,?,?,?,?)',
      [OriginalId, EventId, Code, Severity, Description, DetailsJson, CreatedAt]).

%! verify_original_record(+Conn,+OriginalId,-Integrity).
%  Integrity: intact(Hash) | altered(StoredHash,ComputedHash) | not_found.
verify_original_record(C, OriginalId, Integrity) :-
    ( once(odbc_query(C,
          'SELECT raw_content, sha256 FROM original_record WHERE original_record_id = ?' - [OriginalId],
          row(Raw, StoredHash), []))
    -> crypto_data_hash(Raw, ComputedHash, [algorithm(sha256)]),
       (StoredHash == ComputedHash
       -> Integrity = intact(StoredHash)
       ;  Integrity = altered(StoredHash, ComputedHash))
    ;  Integrity = not_found
    ).

%! append_correction(+Conn,+CaseId,+ParentVersionId,+OriginalId,+EventId,+CorrectionJson,+Reason,+Author,+CreatedAt,-NewVersionId,-CorrectionId).
%  Abre uma versión nueva y añade la corrección; nunca modifica el original.
append_correction(C, CaseId, ParentVersionId, OriginalId, EventId,
                  CorrectionJson, Reason, Author, CreatedAt, NewVersionId, CorrectionId) :-
    with_transaction(C,
      ( execute_update(C,
          'INSERT INTO evidence_version(case_id,parent_version_id,created_at_utc,change_summary) VALUES(?,?,?,?)',
          [CaseId, ParentVersionId, CreatedAt, Reason]),
        last_insert_id(C, NewVersionId),
        execute_update(C,
          'INSERT INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) SELECT ?,evidence_type,evidence_id,evidence_view FROM version_evidence WHERE evidence_version_id = ?',
          [NewVersionId, ParentVersionId]),
        execute_update(C,
          'INSERT INTO correction(evidence_version_id,original_record_id,event_id,correction_json,reason,author,created_at_utc) VALUES(?,?,?,?,?,?,?)',
          [NewVersionId, OriginalId, EventId, CorrectionJson, Reason, Author, CreatedAt]),
        last_insert_id(C, CorrectionId),
        execute_update(C,
          'INSERT INTO version_evidence(evidence_version_id,evidence_type,evidence_id,evidence_view) VALUES(?,?,?,?)',
          [NewVersionId, 'correction', CorrectionId, 'corrected']) )).

%! store_forensic_query(+Conn,+QueryId,+CaseId,+QueryText,+QueryJson,+RequestedAt,+VersionId,+View,+Status,+ResultJson,+AssumptionsJson).
store_forensic_query(C, QueryId, CaseId, QueryText, QueryJson, RequestedAt,
                     VersionId, View, Status, ResultJson, AssumptionsJson) :-
    execute_update(C,
      'INSERT INTO forensic_query(query_id,case_id,query_text,query_json,requested_at_utc,evidence_version_id,evidence_view,status,result_json,assumptions_json,engine_version) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
      [QueryId, CaseId, QueryText, QueryJson, RequestedAt, VersionId, View, Status, ResultJson, AssumptionsJson, 'halley7-prolog-1.0']).

%! link_query_evidence(+Conn,+QueryId,+EvidenceType,+EvidenceId,+Relationship).
link_query_evidence(C, QueryId, EvidenceType, EvidenceId, Relationship) :-
    execute_update(C,
      'INSERT INTO query_evidence(query_id,evidence_type,evidence_id,relationship) VALUES(?,?,?,?)',
      [QueryId, EvidenceType, EvidenceId, Relationship]).

with_transaction(Connection, Goal) :-
    odbc_set_connection(Connection, auto_commit(false)),
    catch(
      ( ( call(Goal)
        -> odbc_end_transaction(Connection, commit),
           odbc_set_connection(Connection, auto_commit(true))
        ;  odbc_end_transaction(Connection, rollback),
           odbc_set_connection(Connection, auto_commit(true)),
           fail
        ) ),
      Error,
      ( catch(odbc_end_transaction(Connection, rollback), _, true),
        catch(odbc_set_connection(Connection, auto_commit(true)), _, true),
        throw(Error) )).
