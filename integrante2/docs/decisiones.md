# Bitácora y decisiones técnicas — Integrante 2

> Las entradas de abajo registran decisiones de implementación de esta entrega. No sustituyen la bitácora diaria de las tres semanas exigida al equipo ni deben hacerse pasar por decisiones tomadas en semanas anteriores.

## ADR-02-01 — Modelo lógico explícito por snapshot

- **Fecha:** 2026-11-30.
- **Contexto:** el plan advierte evitar `assert/retract` global para datos del caso porque consultas concurrentes podrían perder consistencia.
- **Decisión propuesta:** pasar una lista inmutable de hechos a cada predicado. El conjunto representa un snapshot/version explícito.
- **Alternativa descartada:** guardar todos los hechos en predicados dinámicos globales y mutarlos durante consultas.
- **Motivo:** aislamiento, reproducibilidad y facilidad para probar dos consultas en paralelo sin compartir estado mutable.
- **Prueba asociada:** `tests/test_halley7.pl` usa KBs independientes y verifica respuestas ante conflicto/ausencia.

## ADR-02-02 — SQLite + ODBC como perfil local provisional

- **Fecha:** 2026-11-30.
- **Contexto:** el plan ordena que la base se elija en equipo y compara historial, transacciones, concurrencia, conectividad y recuperación.
- **Propuesta:** SQLite para desarrollo reproducible; el esquema usa claves foráneas, transacciones, SHA-256 almacenado y triggers append-only. SWI-Prolog accede por ODBC.
- **Alternativa evaluada:** PostgreSQL con roles, controles de acceso y concurrencia multiusuario más fuerte.
- **Estado:** **pendiente de aprobación del equipo**. No se presenta SQLite como decisión definitiva. Si el equipo selecciona PostgreSQL, se adapta el DDL y el DSN antes de integrar.
- **Prueba asociada:** `scripts/verify_db.py` calcula hash y verifica que `UPDATE`/`DELETE` de `original_record` fallen por trigger.

## ADR-02-03 — Semántica ternaria

- **Fecha:** 2026-11-30.
- **Decisión:** `possible`, `impossible`, `unknown`; ausencia de evidencia produce `unknown`, nunca `impossible` automáticamente.
- **Alternativa descartada:** usar true/false para toda pregunta.
- **Motivo:** el enunciado exige distinguir imposibilidad/falsedad de desconocimiento/no demostrabilidad.
- **Prueba asociada:** `no_data_is_unknown_not_false`, rutas con topología incompleta y conteos agregados.

## Trabajo pendiente de coordinación

- Confirmar DDL/BD final con Personas 1 y 3.
- Recibir los datos reales de las ocho fuentes, contrato definitivo de eventos y lista de anomalías desde Persona 1.
- Confirmar módulos/puertas y permisos con `estacion.csv` y `personal.csv`.
- Ajustar IDs y tipos exactos de consulta con el flujo de Smalltalk.
- Completar la bitácora fechada de cada semana con pruebas reales y commits.
