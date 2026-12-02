# Decisiones técnicas del cierre

Este registro contiene decisiones comprobables de la integración actual. No inventa fechas ni trabajo de semanas anteriores. El PDF pide una bitácora con alternativas y pruebas; el historial de Git del equipo debe aportar las fechas reales del trabajo anterior.

## 2026-12-02 — Requisitos fuente

- **Requisito:** seguir secciones 4–7 y Anexo A del PDF principal. No tomar documentos de integrantes como especificación.
- **Alternativa descartada:** tratar roles, historias de usuario o notas de un integrante como requisitos oficiales.
- **Decisión:** implementar las seis capacidades C1–C6 con los cuatro lenguajes indicados y una base elegida por el equipo.
- **Evidencia:** comparación del sistema con la lista de capacidades y la rúbrica del PDF.

## 2026-12-02 — Base de datos local

- **Requisito:** C5 conserva evidencia original inmutable, registra correcciones aparte y permite reproducir respuestas históricas; el PDF deja que el grupo elija la base.
- **Alternativas:** SQLite local o PostgreSQL administrado con pgAdmin.
- **Decisión de esta entrega:** SQLite, por no depender de un servidor ni de credenciales. No se exige ODBC, DSN ni Devart.
- **Evidencia:** `src/database/schema_sqlite.sql`, `scripts/init_db.py` y `scripts/verify_db.py`.

## 2026-12-02 — Protocolo de integración

- **Alternativas:** invocaciones manuales/archivos sueltos o JSON por HTTP con snapshot versionado.
- **Decisión:** HTTP local para preguntas y lecturas en vivo; JSONL durable para el spool Java y contrato JSON compartido.
- **Evidencia:** servidor Prolog, receptor Java y prueba de integración HTTP.

## 2026-12-02 — Incertidumbre de la evidencia

- **Alternativa descartada:** inferir identidad por conteos de presencia o convertir ausencia de registro en negación.
- **Decisión:** representar certeza en tres valores, conservar anomalías y citar evidencia/limitaciones en cada respuesta.
- **Evidencia:** pruebas Prolog para desconocido, conflicto, apagones, puertas y ruta cíclica.

## Registro pendiente que no se falsifica

La rúbrica solicita decisiones fechadas a lo largo de las tres semanas y coherentes con commits Git. Esta sesión solo puede registrar decisiones del cierre; no afirma haber reconstruido una bitácora histórica que no está en el PDF ni en el historial verificable.
