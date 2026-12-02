# Pruebas del proyecto

Las pruebas siguen los criterios C1–C6 del PDF principal. Ejecútalas desde PowerShell en la carpeta raíz del proyecto.

## Pruebas automatizadas

```powershell
.\src\haskell\test.ps1
swipl -q -s .\src\prolog\run_tests.pl
.\src\java\test.ps1
.\tests\integration\test_prolog_server.ps1
python scripts/verify_db.py --db data/halley7.sqlite
```

Para validar también la interfaz Smalltalk en Pharo 14, indica las rutas de su VM y su imagen:

```powershell
.\tests\integration\test_smalltalk.ps1 -PharoVm '<ruta>\PharoConsole.exe' -PharoImage '<ruta>\Pharo.image'
```

Si `python` no está en PATH, sustituye `python` por la ruta del ejecutable Python instalado. Las pruebas Java e integración HTTP abren puertos locales; una regla de firewall puede solicitar autorización.

## Escenarios cubiertos

- Alias de módulos, registros corruptos, duplicados, contradicciones y tiempos imprecisos.
- Presencia agregada no identifica a una persona; falta de evidencia produce `unknown`.
- Ruta de seis minutos posible, ruta demasiado rápida imposible con topología completa, terminación en grafo cíclico e incertidumbre con topología incompleta.
- Permiso y denegación de tarjeta, palanca P8, apagón, puertas internas y falta de lector en P1/P6.
- Recepción concurrente de eventos, reintento idempotente, colisión de ID y recuperación del spool.
- Inmutabilidad del original, corrección versionada, consulta original/corregida y reconstrucción del historial con evidencias.
- Integración Pharo, Java y Prolog: consultas concurrentes, aviso de evento en vivo y generación del informe con cronología y respuestas.

Los datos de `tests/fixtures/member1-demo` son fixtures sintéticos para pruebas unitarias; no deben citarse como evidencia del caso.

