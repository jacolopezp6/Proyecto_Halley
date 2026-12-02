# Arquitectura del Integrante 2

## Responsabilidad

C2 ejecuta razonamiento lógico propio en Prolog. C5 conserva evidencia, versiones, correcciones y consultas históricas en una base relacional. La capa Prolog no funciona como almacén pasivo: unifica hechos, evalúa reglas, busca rutas y produce explicaciones con referencias.

## Vista lógica

```text
Haskell/Java (Integrante 1)
       │ eventos normalizados + anomalías + referencias originales
       ▼
Contrato común JSON ───────► Persistencia C5 (SQLite propuesta / ODBC)
       │                                  │
       ▼                                  ├── originales inmutables + SHA-256
Adaptador Prolog                            ├── eventos y anomalías append-only
       │                                  ├── correcciones + versiones
       ▼                                  └── consultas históricas + citas
Motor C2
  ├── personas / tarjetas / permisos
  ├── módulos / puertas / pasillos
  ├── tiempos / apagones / P8
  ├── búsqueda de rutas sin ciclos
  └── answer(possible|impossible|unknown,...)
       │
       ▼
Smalltalk (Integrante 3): status, resumen, evidencia, versión, supuestos
```

## Aislamiento y concurrencia

- Cada consulta recibe una lista de hechos que representa un snapshot/version de evidencia. El motor no cambia ese conjunto mediante `assert/1` o `retract/1`.
- La conexión ODBC se pasa como argumento a las operaciones de persistencia; no hay un handle global compartido por todos los investigadores.
- Cada consulta histórica registra la versión, la vista (`original` o `corrected`), los supuestos y los IDs de evidencia. Para reconstruirla se vuelve a leer esa versión, no el estado actual de la interfaz.
- Las escrituras compuestas de corrección se agrupan en una transacción; ante error se revierte el cambio.

## Límites conocidos

El PDF define el anillo COM-DOR-LAB-A-LAB-B-GEN-RAD-COM y las conexiones GEN-ALM-EXT, pero no incluye aquí el mapa detallado puerta-módulo. Las puertas P1/P6 se modelan como sin lector; P8 como palanca de emergencia. No se inventa a qué módulos concretos conecta P1/P6/P8. Los datos definitivos deben venir de `estacion.csv` y del enunciado completo.
