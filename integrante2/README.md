 HALLEY-7  integrante 2

**Responsable:** Alecxon Henao Henao (`AlecxonHenaoSenseI-Alecx`, identificador suministrado)  
**Capacidades:** C2 — Consultas forenses (Prolog) · C5 — Custodia e historial de evidencia (SQLite propuesto + interfaz ODBC)

Esta carpeta contiene una implementacion separada y preparada para integrarse al repositorio del equipo. Sigue el plan `Plan_Detallado.pdf`, paginas 4–5: razonamiento logico con resultados `possible / impossible / unknown`, recorridos de dos minutos por conexion, reglas de apagon y P8, y persistencia que conserva originales, correcciones, inventario por snapshot y respuestas historicas.

> **Limite de alcance:** el PDF de planificacion no contiene `tarjetas.csv`, `radio.txt`, `energia.json`, `presencia.csv`, `temperatura.csv`, `bitacora.txt`, `personal.csv` ni `estacion.csv`. Por eso no se inventan personas, permisos, horarios, puertas ni conclusiones del caso. `tests/fixtures/case_contract_demo.json` y `prolog/demo_case.pl` son datos sinteticos de demostracion, no evidencia real de Halley-7.

 1. Estructura

```text
halley7_integrante2/
├── prolog/
│   ├── halley7.pl             # Motor logico C2 (sin estado global del caso)
│   ├── event_adapter.pl       # Adaptador del contrato JSON normalizado
│   ├── persistence_odbc.pl   # Operaciones C5 sobre SQLite via ODBC
│   ├── demo_case.pl           # Fixture didactico, totalmente sintetico
│   ├── run_demo.pl            # Demostracion local
│   └── run_tests.pl           # Ejecutor de pruebas PlUnit
├── db/
│   └── schema_sqlite.sql      # Esquema, claves, indices y triggers append-only
├── docs/
│   ├── arquitectura.md
│   ├── contrato_eventos.md
│   ├── modelo_custodia.md
│   ├── consultas_y_semantica.md
│   ├── decisiones.md
│   ├── pruebas.md
│   └── sustentacion.md
├── tests/
│   ├── test_halley7.pl
│   └── fixtures/case_contract_demo.json
└── scripts/
    ├── init_db.py             # Inicializa SQLite con Python estandar
    └── verify_db.py           # Verifica hashes y triggers de inmutabilidad
```

 2. Requisitos

- SWI-Prolog 9.x (incluye PlUnit y las bibliotecas `http/json` y `crypto`).
- Python 3.10 o superior, solo para inicializar/verificar la base local.
- Para conectar Prolog con SQLite: controlador ODBC de SQLite y un DSN llamado `halley7`. La seleccion de motor debe aprobarla el equipo; SQLite queda como **propuesta reproducible de desarrollo**, no como decision unilateral.

 3. Probar C2

Desde esta carpeta:

```bash
swipl -q -s prolog/run_tests.pl
swipl -q -s prolog/run_demo.pl
```

En Windows PowerShell los mismos comandos funcionan si `swipl.exe` esta en `PATH`.

4. Crear y verificar C5

```bash
python scripts/init_db.py --db data/halley7.sqlite
python scripts/verify_db.py --db data/halley7.sqlite
```

El inicializador crea el esquema, activa claves foraneas y deja una base vacia: no carga evidencia ficticia. El verificador inserta una fuente y un registro de prueba dentro de una transaccion temporal, calcula SHA-256 y comprueba que el trigger impide `UPDATE` y `DELETE`. La prueba se revierte y no deja datos de demostracion.

 DSN ODBC

Configura un DSN de sistema o usuario llamado `halley7` que apunte a `data/halley7.sqlite`, usando el controlador SQLite ODBC instalado. Despues prueba desde SWI-Prolog:

```prolog
?- use_module(prolog/persistence_odbc).
?- connect_db('halley7', C), disconnect_db(C).
```

Si la base se crea en otra ruta, actualiza el DSN. No guardes contrasenas ni rutas de maquinas personales en Git.

 5. Integracion con los otros integrantes

- **Integrante 1 (Haskell/Java):** entregar eventos normalizados segun `docs/contrato_eventos.md`. El adaptador acepta el JSON documentado; no debe convertir un conteo de presencia en una persona.
- **Integrante 3 (Smalltalk):** consumir respuestas con `status`, `summary`, `evidence_ids`, `evidence_version`, `view` y `assumptions`. Cada consulta persistida debe fijar una version.
- **Equipo:** confirmar la tecnologia de base de datos, los identificadores definitivos, la politica de zona horaria y la asignacion real de puertas a modulos antes de cargar datos oficiales.

 6. Flujo de trabajo de Git

Esta entrega no esta vinculada aun al repositorio remoto del equipo (no se proporciono URL/repositorio ni rama base). Para subirla como trabajo individual:

```bash
git clone <URL_DEL_REPOSITORIO_DEL_EQUIPO>
cd <carpeta-del-repo>
git switch -c feat/integrante-2-prolog-custodia
# Copia el contenido de esta carpeta dentro del repositorio, respetando su estructura.
git status
git add halley7_integrante2
git commit -m "feat(integrante-2): implementa consultas y custodia forense"
git push -u origin feat/integrante-2-prolog-custodia
```

Si el equipo acordo otra estructura, integra los directorios `prolog/`, `db/`, `docs/` y `tests/` en las rutas acordadas, evitando sobrescribir archivos de los demas. Configura tu identidad local con los datos reales de tu cuenta antes del commit:

```bash
git config user.name "Alecxon Henao Henao"
git config user.email "TU_CORREO_DE_GIT"
```

**No se ha hecho un push remoto:** el identificador compartido no permite deducir el repositorio ni su URL. Al tener la URL, la rama principal y el arbol del proyecto puedo adaptar esta entrega exactamente a la estructura real.

## 7. Estado honesto de validacion

- El esquema SQL y los scripts Python se validan localmente con SQLite.
- El codigo SWI-Prolog y las pruebas PlUnit quedan incluidos, pero este entorno de preparacion no dispone de `swipl`; por eso no afirmo que la suite Prolog se haya ejecutado aqui. Ejecutala en tu equipo y conserva la salida como evidencia de Git.
- No hay datos reales del caso, por lo que la demostracion sintetica no prueba la reconstruccion real de Irene Valcarcel.
