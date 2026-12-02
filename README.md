# Proyecto Halley-7

Sistema forense del caso Halley-7. La especificación usada para esta entrega es el PDF principal `Proyecto_Halley7.docx.pdf`; las seis fuentes y dos referencias transcritas de su Anexo A están en `data/`.

## Tecnologías y responsabilidades

El PDF exige Haskell, Prolog, Java, el lenguaje asignado al grupo (Smalltalk) y una base de datos elegida por el equipo. También exige que cada lenguaje tenga entrada, lógica y salida propias, comunicación automática y un arranque documentado.

| Capacidad | Implementación del proyecto |
|---|---|
| C1. Integrar las seis fuentes | Haskell valida, normaliza, conserva errores/duplicados y genera línea de tiempo y eventos JSONL. |
| C2. Responder preguntas | Prolog razona sobre ubicaciones, rutas, tarjetas, puertas y evidencia; devuelve `possible`, `impossible` o `unknown`. |
| C3. Recibir lecturas en vivo | Java valida lecturas, evita perderlas con un spool persistente y permite reintentos idempotentes. |
| C4. Atender investigadores concurrentes | Smalltalk mantiene preguntas/respuestas por investigador, las envía concurrentemente y notifica evidencia nueva. |
| C5. Custodiar evidencia | SQLite guarda el esquema de originales, versiones, correcciones y consultas; Python usa solo la biblioteca estándar `sqlite3` para preparar/verificar la base. |
| C6. Producir informe | Haskell produce línea de tiempo y anomalías; Smalltalk incorpora las respuestas y sus evidencias. |

**Base elegida para esta entrega:** SQLite local. El PDF deja que el grupo elija la base; SQLite evita configurar un servidor. `pgAdmin` administra servidores PostgreSQL y no abre el archivo SQLite. ODBC/Devart/DSN no son requisitos del PDF ni del arranque.

Python se limita a tareas auxiliares de JSON y SQLite; no reemplaza ninguna de las cuatro capacidades que el PDF asigna a Haskell, Prolog, Java y Smalltalk. No se requieren paquetes Python externos.

## Datos

`data/raw/` contiene `tarjetas.csv`, `radio.txt`, `energia.json`, `presencia.csv`, `temperatura.csv` y `bitacora.txt`. `data/reference/` contiene `personal.csv` y `estacion.csv`. Son transcripciones del Anexo A, no archivos digitales originales recuperados; esa procedencia se conserva en el informe.

Los datos de `tests/fixtures/` son sintéticos y solo sirven para probar validaciones. Nunca sustituyen los ocho conjuntos del Anexo A.

## Requisitos disponibles en el equipo

- GHC 9.x y SWI-Prolog 9.x.
- JDK 17 o posterior.
- Python 3 (solo biblioteca estándar para auxiliares SQLite/JSON).
- Pharo con Zinc y STON para ejecutar Smalltalk.

No hay dependencias adicionales de Python ni se necesita instalar un controlador ODBC.

## Arranque integrado

Abre PowerShell en la carpeta del proyecto y ejecuta:

```powershell
.\start_project.ps1
```

El script regenera el informe y el snapshot, inicializa/verifica SQLite, compila Java y mantiene en ejecución los servicios HTTP de Prolog y Java. Pulsa **Ctrl+C** para detenerlos. Smalltalk se carga en la imagen Pharo con la instrucción de `src/smalltalk/README.md`.

## Verificación

Desde la raíz del proyecto:

```powershell
.\src\haskell\test.ps1
& 'C:\Program Files\swipl\bin\swipl.exe' -q -s .\src\prolog\run_tests.pl
.\src\java\test.ps1
python .\scripts\verify_db.py --db .\data\halley7.sqlite
.\tests\integration\test_prolog_server.ps1
.\tests\integration\test_smalltalk.ps1 -PharoVm '<ruta>\PharoConsole.exe' -PharoImage '<ruta>\Pharo.image'
```

La integración Prolog/SQLite usa una base temporal. Las pruebas Java usan puertos locales.

La arquitectura, decisiones, pruebas y guion de exposición están en `docs/`. Las notas de estudiantes se sustituyeron por documentación del sistema; no se presentan acuerdos de integrantes como requisitos oficiales.

## Uso básico de la API Prolog

La API local queda en `http://127.0.0.1:8081/v1/queries`; Java recibe lecturas en `http://127.0.0.1:8082/v1/events`. Ejemplo de pregunta:

```json
{
  "query_id": "Q-DEMO-1",
  "query_type": "route_feasible",
  "question": "¿Se puede llegar de COM a LAB-B en seis minutos?",
  "params": {"from": "COM", "to": "LAB-B", "available_minutes": 6}
}
```

La respuesta incluye estado, explicación, IDs de evidencia, supuestos y versión del conjunto de datos. El sistema no convierte falta de evidencia en imposibilidad.
