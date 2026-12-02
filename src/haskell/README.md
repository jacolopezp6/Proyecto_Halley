# Componente Haskell — Halley-7

Integra seis fuentes y dos referencias, preserva el texto recibido por fila, registra procedencia SHA-256, produce anomalías y genera una línea temporal e informe Markdown. El contrato JSONL de salida alimenta `scripts/build_case.py` para crear el snapshot consultable por Prolog.

## Ejecución en Windows

Desde esta carpeta:

```powershell
.\run.ps1 ..\..\data ..\..\data\live\report.md ..\..\data\live\normalized-events.jsonl
.\test.ps1
```

Para utilizar los fixtures sintéticos internos, ejecuta simplemente `.\run.ps1`; el directorio predeterminado es `data/demo`.

## Datos reales transcritos

Se adaptaron parsers para los encabezados/formatos vistos en el Anexo A: CSV con separador semicolon donde corresponde, tiempos aproximados conservados como inciertos, energía JSON anidada, alias de radio, épocas Unix y registros corruptos/duplicados sin descartarlos. Las rutas se generan para el contrato Prolog. Los archivos de `data/raw` y `data/reference` son transcripciones de los ocho conjuntos de datos del Anexo A, la única fuente disponible para este equipo; el proyecto los usa como datos de entrada y conserva esa procedencia.

El componente no infiere identidades desde conteos de presencia ni completa precisión temporal ausente. `data/live/events.jsonl`, cuando existe, se incorpora como spool durable de Java y el informe indica su procedencia. Un registro inválido queda reportado en lugar de desaparecer.

## Pruebas y artefactos

`test.ps1` compila el paquete con advertencias como errores y ejecuta sus comprobaciones con fixtures, incluido el vector SHA-256 conocido y el mapeo al contrato Prolog. `run.ps1` genera el informe y JSONL en las rutas indicadas. La integración de respuestas Prolog queda a cargo del cliente Smalltalk, que conserva la respuesta completa, IDs de evidencia, supuestos y versión consultada.
