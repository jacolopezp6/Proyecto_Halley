# Arquitectura según el PDF principal

## Tecnologías obligatorias

El enunciado (secciones 4 y 5) pide cuatro lenguajes: Haskell, Prolog, Java y el lenguaje asignado al grupo, Smalltalk. Además pide una base de datos elegida por el equipo. No asigna lenguajes a capacidades ni prescribe proveedor de base o protocolo: esa justificación corresponde al equipo.

## Capacidades y flujo

```text
6 fuentes + 2 referencias del Anexo A
                 │
                 ▼
         Haskell: C1 y C6
     JSONL de eventos + informe
                 │
          adaptador de formato
                 ▼
       Prolog: C2 / HTTP 8081 ◄──── Smalltalk: C4
       snapshot lógico              consultas concurrentes,
                 ▲                  registro por investigador,
                 │                  avisos e informe combinado
                 │
       Java: C3 / HTTP 8082 ◄── simulador de lecturas
       spool JSONL durable

 SQLite: C5, originales/versiones/correcciones/consultas
```

- **Haskell — C1:** lee todas las fuentes; conserva incluso registros dañados, repetidos o contradictorios; normaliza tiempo e identidad con su certeza y procedencia.
- **Prolog — C2:** calcula posibles ubicaciones y recorridos, evalúa accesos y cita la evidencia. Distingue `possible`, `impossible` y `unknown`.
- **Java — C3:** recibe tarjeta, presencia y temperatura, valida el evento y lo escribe de forma durable antes de confirmarlo. Reintentos iguales son idempotentes; IDs con contenido distinto se rechazan.
- **Smalltalk — C4:** permite consultas simultáneas por investigador, conserva sus respuestas y avisa al recibir evidencia nueva.
- **SQLite — C5:** conserva originales, hash, eventos, versiones, correcciones y consultas. Es la base seleccionada para este prototipo local porque el PDF permite elegir y no hace falta un servidor.
- **Haskell + Smalltalk — C6:** producen la cronología/problemas y añaden respuestas, evidencias y versiones.

## Comunicación

Los datos entre componentes se expresan como JSON UTF-8. Haskell escribe `data/live/normalized-events.jsonl`; el constructor de caso crea `data/live/case.json`; Java recibe `POST /v1/events` en 8082 y expone el spool por `GET`; Smalltalk usa HTTP para enviar consultas a Prolog en 8081 y consultar el feed Java. Prolog carga un snapshot inmutable al iniciar, así dos preguntas simultáneas usan la misma versión.

La base elegida es SQLite. Python se limita a utilidades con `sqlite3` estándar y a la adaptación JSON necesaria para preparar la entrada de Prolog; las capacidades C1-C4 permanecen implementadas en los cuatro lenguajes exigidos.

## Límites derivados del PDF

El mapa de pasillos es el anillo COM-DOR-LAB-A-LAB-B-GEN-RAD-COM más GEN-ALM-EXT, con dos minutos por conexión. El anexo no define qué módulos conecta cada puerta: el sistema no inventa esa relación. Presencia cuenta personas, no identifica individuos. Cuando falta energía, los lectores dejan de registrar y las puertas internas se desbloquean. P8 tiene palanca de emergencia. Las respuestas reflejan estos límites con supuestos explícitos.
