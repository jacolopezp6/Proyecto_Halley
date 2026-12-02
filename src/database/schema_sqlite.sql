-- HALLEY-7 / C5 — SQLite propuesta para desarrollo reproducible.
-- No contiene datos reales ni semillas. Ejecutar con PRAGMA foreign_keys=ON.
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

CREATE TABLE IF NOT EXISTS forensic_case (
    case_id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    created_at_utc TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS source_file (
    source_id INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id TEXT NOT NULL REFERENCES forensic_case(case_id),
    file_name TEXT NOT NULL,
    format TEXT NOT NULL,
    content_sha256 TEXT NOT NULL CHECK(length(content_sha256) = 64),
    time_standard TEXT NOT NULL,
    ingested_at_utc TEXT NOT NULL
);

-- Cada línea/fila recibida se conserva aunque esté corrupta, repetida o contradictoria.
CREATE TABLE IF NOT EXISTS original_record (
    original_record_id INTEGER PRIMARY KEY AUTOINCREMENT,
    source_id INTEGER NOT NULL REFERENCES source_file(source_id),
    record_ordinal INTEGER NOT NULL CHECK(record_ordinal >= 1),
    raw_content TEXT NOT NULL,
    sha256 TEXT NOT NULL CHECK(length(sha256) = 64),
    received_at_utc TEXT NOT NULL,
    metadata_json TEXT NOT NULL DEFAULT '{}',
    UNIQUE(source_id, record_ordinal)
);

CREATE TABLE IF NOT EXISTS normalized_event (
    event_id TEXT PRIMARY KEY,
    original_record_id INTEGER REFERENCES original_record(original_record_id),
    event_type TEXT NOT NULL,
    occurred_at_utc TEXT,
    raw_timestamp TEXT,
    time_certainty TEXT NOT NULL CHECK(time_certainty IN ('exact','approximate','unresolved')),
    payload_json TEXT NOT NULL,
    validation_status TEXT NOT NULL CHECK(validation_status IN ('valid','ambiguous','rejected','conflicting')),
    created_at_utc TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS anomaly (
    anomaly_id INTEGER PRIMARY KEY AUTOINCREMENT,
    original_record_id INTEGER REFERENCES original_record(original_record_id),
    event_id TEXT REFERENCES normalized_event(event_id),
    code TEXT NOT NULL,
    severity TEXT NOT NULL CHECK(severity IN ('info','warning','error','critical')),
    description TEXT NOT NULL,
    details_json TEXT NOT NULL DEFAULT '{}',
    created_at_utc TEXT NOT NULL
);

-- Versiones append-only: una corrección añade una nueva versión; no reemplaza el original.
CREATE TABLE IF NOT EXISTS evidence_version (
    evidence_version_id INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id TEXT NOT NULL REFERENCES forensic_case(case_id),
    parent_version_id INTEGER REFERENCES evidence_version(evidence_version_id),
    created_at_utc TEXT NOT NULL,
    change_summary TEXT NOT NULL,
    dataset_version TEXT NOT NULL DEFAULT '',
    UNIQUE(case_id, evidence_version_id)
);


CREATE TABLE IF NOT EXISTS version_evidence (
    version_evidence_id INTEGER PRIMARY KEY AUTOINCREMENT,
    evidence_version_id INTEGER NOT NULL REFERENCES evidence_version(evidence_version_id),
    evidence_type TEXT NOT NULL CHECK(evidence_type IN ('source','original_record','event','anomaly','correction')),
    evidence_id TEXT NOT NULL,
    evidence_view TEXT NOT NULL CHECK(evidence_view IN ('original','corrected')),
    UNIQUE(evidence_version_id, evidence_type, evidence_id, evidence_view)
);

CREATE TABLE IF NOT EXISTS correction (
    correction_id INTEGER PRIMARY KEY AUTOINCREMENT,
    evidence_version_id INTEGER NOT NULL REFERENCES evidence_version(evidence_version_id),
    original_record_id INTEGER REFERENCES original_record(original_record_id),
    event_id TEXT REFERENCES normalized_event(event_id),
    correction_json TEXT NOT NULL,
    reason TEXT NOT NULL,
    author TEXT NOT NULL,
    created_at_utc TEXT NOT NULL,
    CHECK(original_record_id IS NOT NULL OR event_id IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS forensic_query (
    query_id TEXT PRIMARY KEY,
    case_id TEXT NOT NULL REFERENCES forensic_case(case_id),
    query_text TEXT NOT NULL,
    query_json TEXT NOT NULL,
    requested_at_utc TEXT NOT NULL,
    evidence_version_id INTEGER NOT NULL REFERENCES evidence_version(evidence_version_id),
    evidence_view TEXT NOT NULL CHECK(evidence_view IN ('original','corrected')),
    status TEXT NOT NULL CHECK(status IN ('possible','impossible','unknown')),
    result_json TEXT NOT NULL,
    assumptions_json TEXT NOT NULL DEFAULT '[]',
    engine_version TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS query_evidence (
    query_evidence_id INTEGER PRIMARY KEY AUTOINCREMENT,
    query_id TEXT NOT NULL REFERENCES forensic_query(query_id),
    evidence_type TEXT NOT NULL CHECK(evidence_type IN ('event','original_record','anomaly','correction','source')),
    evidence_id TEXT NOT NULL,
    relationship TEXT NOT NULL CHECK(relationship IN ('supports','contradicts','context')),
    UNIQUE(query_id, evidence_type, evidence_id, relationship)
);

CREATE TABLE IF NOT EXISTS audit_log (
    audit_id INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id TEXT NOT NULL REFERENCES forensic_case(case_id),
    actor TEXT NOT NULL,
    action TEXT NOT NULL,
    target_type TEXT NOT NULL,
    target_id TEXT NOT NULL,
    occurred_at_utc TEXT NOT NULL,
    details_json TEXT NOT NULL DEFAULT '{}'
);

CREATE INDEX IF NOT EXISTS idx_original_source_ordinal ON original_record(source_id, record_ordinal);
CREATE INDEX IF NOT EXISTS idx_event_time ON normalized_event(occurred_at_utc);
CREATE INDEX IF NOT EXISTS idx_event_type_status ON normalized_event(event_type, validation_status);
CREATE INDEX IF NOT EXISTS idx_anomaly_record ON anomaly(original_record_id);
CREATE INDEX IF NOT EXISTS idx_correction_version ON correction(evidence_version_id);
CREATE INDEX IF NOT EXISTS idx_version_evidence_version ON version_evidence(evidence_version_id);
CREATE INDEX IF NOT EXISTS idx_query_version ON forensic_query(evidence_version_id);
CREATE INDEX IF NOT EXISTS idx_query_evidence_query ON query_evidence(query_id);

-- Protección en BD: los originales y los elementos históricos son inmutables.
CREATE TRIGGER IF NOT EXISTS trg_original_no_update
BEFORE UPDATE ON original_record BEGIN
    SELECT RAISE(ABORT, 'original_record is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_original_no_delete
BEFORE DELETE ON original_record BEGIN
    SELECT RAISE(ABORT, 'original_record is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_source_no_update
BEFORE UPDATE ON source_file BEGIN
    SELECT RAISE(ABORT, 'source_file is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_source_no_delete
BEFORE DELETE ON source_file BEGIN
    SELECT RAISE(ABORT, 'source_file is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_event_no_update
BEFORE UPDATE ON normalized_event BEGIN
    SELECT RAISE(ABORT, 'normalized_event is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_event_no_delete
BEFORE DELETE ON normalized_event BEGIN
    SELECT RAISE(ABORT, 'normalized_event is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_anomaly_no_update
BEFORE UPDATE ON anomaly BEGIN
    SELECT RAISE(ABORT, 'anomaly is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_anomaly_no_delete
BEFORE DELETE ON anomaly BEGIN
    SELECT RAISE(ABORT, 'anomaly is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_correction_no_update
BEFORE UPDATE ON correction BEGIN
    SELECT RAISE(ABORT, 'correction is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_correction_no_delete
BEFORE DELETE ON correction BEGIN
    SELECT RAISE(ABORT, 'correction is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_query_no_update
BEFORE UPDATE ON forensic_query BEGIN
    SELECT RAISE(ABORT, 'forensic_query is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_query_no_delete
BEFORE DELETE ON forensic_query BEGIN
    SELECT RAISE(ABORT, 'forensic_query is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_evidence_version_no_update
BEFORE UPDATE ON evidence_version BEGIN
    SELECT RAISE(ABORT, 'evidence_version is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_evidence_version_no_delete
BEFORE DELETE ON evidence_version BEGIN
    SELECT RAISE(ABORT, 'evidence_version is append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_query_evidence_no_update
BEFORE UPDATE ON query_evidence BEGIN
    SELECT RAISE(ABORT, 'query_evidence is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_query_evidence_no_delete
BEFORE DELETE ON query_evidence BEGIN
    SELECT RAISE(ABORT, 'query_evidence is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_audit_no_update
BEFORE UPDATE ON audit_log BEGIN
    SELECT RAISE(ABORT, 'audit_log is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_audit_no_delete
BEFORE DELETE ON audit_log BEGIN
    SELECT RAISE(ABORT, 'audit_log is append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_version_evidence_no_update
BEFORE UPDATE ON version_evidence BEGIN
    SELECT RAISE(ABORT, 'version_evidence is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_version_evidence_no_delete
BEFORE DELETE ON version_evidence BEGIN
    SELECT RAISE(ABORT, 'version_evidence is append-only');
END;
