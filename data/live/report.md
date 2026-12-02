# Halley-7 — informe de ingesta

> Datos transcritos del Anexo A del PDF recibido, única fuente del equipo; las anomalías y la incertidumbre temporal se conservan en este informe.

## Resumen

- Registros procesados: 73
- Registros válidos: 61
- Registros con anomalías: 12
- Eventos sin hora UTC interpretable: 22

## Línea de tiempo (UTC)

| UTC | Fuente | Registro | Tipo | Estado | Contenido |
|---|---|---|---|---|---|
| 2041-06-14T00:12:04Z | tarjetas.csv | line:2 | CardRead | Valid | canonical_person_id=IV-07; card_id=IV-07; desde=DOR; fecha_hora=2041-06-14T00:12:04; hacia=LAB-A; identity_as_recorded=IV-07; puerta=P2; reader_id=P2; resultado=OK; tarjeta=IV-07; timestamp_utc=2041-06-14T00:12:04Z |
| 2041-06-14T00:30:41Z | tarjetas.csv | line:3 | CardRead | Valid | canonical_person_id=IV-07; card_id=IV-07; desde=LAB-A; fecha_hora=2041-06-14T00:30:41; hacia=LAB-B; identity_as_recorded=IV-07; puerta=P3; reader_id=P3; resultado=OK; tarjeta=IV-07; timestamp_utc=2041-06-14T00:30:41Z |
| 2041-06-14T00:52:00Z | radio.txt | line:2 | RadioMessage | Valid | canonical_person_id=LP-04; identity_as_recorded=Petrov; label=Petrov; message=Okafor, aquí radio. La doctora sigue en el B, dice que no la esperen para la cena.; speaker=Petrov; timestamp_utc=2041-06-14T00:52:00Z |
| 2041-06-14T01:08:15Z | tarjetas.csv | line:4 | CardRead | Valid | canonical_person_id=MR-03; card_id=MR-03; desde=RAD; fecha_hora=2041-06-14T01:08:15; hacia=GEN; identity_as_recorded=MR-03; puerta=P5; reader_id=P5; resultado=OK; tarjeta=MR-03; timestamp_utc=2041-06-14T01:08:15Z |
| 2041-06-14T01:20:33Z | tarjetas.csv | line:5 | CardRead | Valid | canonical_person_id=IV-07; card_id=IV-07; desde=LAB-B; fecha_hora=2041-06-14T01:20:33; hacia=GEN; identity_as_recorded=IV-07; puerta=P4; reader_id=P4; resultado=OK; tarjeta=IV-07; timestamp_utc=2041-06-14T01:20:33Z |
| 2041-06-14T01:20:33Z | tarjetas.csv | line:6 | CardRead | DuplicateCandidate | canonical_person_id=IV-07; card_id=IV-07; desde=LAB-B; fecha_hora=2041-06-14T01:20:33; hacia=GEN; identity_as_recorded=IV-07; puerta=P4; reader_id=P4; resultado=OK; tarjeta=IV-07; timestamp_utc=2041-06-14T01:20:33Z |
| 2041-06-14T01:27:00Z | radio.txt | line:3 | RadioMessage | Valid | canonical_person_id=JS-01; identity_as_recorded=Okafor; label=Okafor; message=Doc, ¿puedes revisar a Kimura? Tiene fiebre.; speaker=Okafor; timestamp_utc=2041-06-14T01:27:00Z |
| 2041-06-14T01:28:00Z | radio.txt | line:4 | RadioMessage | Valid | canonical_person_id=DV-02; identity_as_recorded=Vidal; label=Vidal; message=Voy para dormitorios.; speaker=Vidal; timestamp_utc=2041-06-14T01:28:00Z |
| 2041-06-14T01:30:00Z | energia.json | record:1 | EnergyReading | Valid | consumo_kw_ALM=0.2; consumo_kw_COM=2.1; consumo_kw_DOR=1.4; consumo_kw_GEN=5.2; consumo_kw_LAB-A=0.3; consumo_kw_LAB-B=0.9; consumo_kw_RAD=1.1; timestamp_utc=2041-06-14T01:30:00Z; tipo=consumo_kw; ts=2041-06-14T01:30:00 |
| 2041-06-14T01:30:00Z | presencia.csv | line:2 | PresenceReading | Valid | count=1; hora=01.30; module=COM; modulo=COM; personas=1; timestamp_utc=2041-06-14T01:30:00Z |
| 2041-06-14T01:30:00Z | presencia.csv | line:3 | PresenceReading | Valid | count=2; hora=01.30; module=DOR; modulo=DOR; personas=2; timestamp_utc=2041-06-14T01:30:00Z |
| 2041-06-14T01:30:00Z | presencia.csv | line:4 | PresenceReading | Valid | count=0; hora=01.30; module=LAB-A; modulo=LAB-A; personas=0; timestamp_utc=2041-06-14T01:30:00Z |
| 2041-06-14T01:30:00Z | presencia.csv | line:5 | PresenceReading | Valid | count=0; hora=01.30; module=LAB-B; modulo=LAB-B; personas=0; timestamp_utc=2041-06-14T01:30:00Z |
| 2041-06-14T01:30:00Z | presencia.csv | line:6 | PresenceReading | Valid | count=2; hora=01.30; module=GEN; modulo=GEN; personas=2; timestamp_utc=2041-06-14T01:30:00Z |
| 2041-06-14T01:30:00Z | presencia.csv | line:7 | PresenceReading | Valid | count=1; hora=01.30; module=RAD; modulo=RAD; personas=1; timestamp_utc=2041-06-14T01:30:00Z |
| 2041-06-14T01:30:00Z | presencia.csv | line:8 | PresenceReading | Valid | count=0; hora=01.30; module=ALM; modulo=ALM; personas=0; timestamp_utc=2041-06-14T01:30:00Z |
| 2041-06-14T01:30:00Z | temperatura.csv | line:2 | TemperatureReading | Valid | celsius=12.0; epoch=2254786200; module=T-ALM; sensor=T-ALM; temp_c=12.0 |
| 2041-06-14T01:30:00Z | temperatura.csv | line:3 | TemperatureReading | Valid | celsius=-38.2; epoch=2254786200; module=T-EXT; sensor=T-EXT; temp_c=-38.2 |
| 2041-06-14T01:35:02Z | tarjetas.csv | line:7 | CardRead | Valid | canonical_person_id=MR-03; card_id=MR-03; desde=GEN; fecha_hora=2041-06-14T01:35:02; hacia=RAD; identity_as_recorded=MR-03; puerta=P5; reader_id=P5; resultado=OK; tarjeta=MR-03; timestamp_utc=2041-06-14T01:35:02Z |
| 2041-06-14T01:39:47Z | tarjetas.csv | line:9 | CardRead | Valid | canonical_person_id=LP-04; card_id=LP-04; desde=GEN; fecha_hora=2041-06-14T01:39:47; hacia=ALM; identity_as_recorded=LP-04; puerta=P7; reader_id=P7; resultado=OK; tarjeta=LP-04; timestamp_utc=2041-06-14T01:39:47Z |
| 2041-06-14T01:40:00Z | energia.json | record:2 | EnergyReading | Valid | afecta=; nota=RAD continua con baterias; timestamp_utc=2041-06-14T01:40:00Z; tipo=corte; ts=2041-06-14T01:40:00 |
| 2041-06-14T01:40:00Z | presencia.csv | line:9 | PresenceReading | Valid | count=SIN_ENERGIA; hora=01.40; module=*; modulo=*; personas=SIN_ENERGIA; timestamp_utc=2041-06-14T01:40:00Z |
| 2041-06-14T01:40:00Z | temperatura.csv | line:4 | TemperatureReading | Valid | celsius=12.1; epoch=2254786800; module=T-ALM; sensor=T-ALM; temp_c=12.1 |
| 2041-06-14T01:40:00Z | temperatura.csv | line:5 | TemperatureReading | Valid | celsius=-38.4; epoch=2254786800; module=T-EXT; sensor=T-EXT; temp_c=-38.4 |
| 2041-06-14T01:47:00Z | radio.txt | line:5 | RadioMessage | Valid | canonical_person_id=LP-04; identity_as_recorded=Petrov; label=Petrov; message=Se fue la luz. Otra vez.; speaker=Petrov; timestamp_utc=2041-06-14T01:47:00Z |
| 2041-06-14T01:50:00Z | temperatura.csv | line:6 | TemperatureReading | Valid | celsius=11.8; epoch=2254787400; module=T-ALM; sensor=T-ALM; temp_c=11.8 |
| 2041-06-14T01:50:00Z | temperatura.csv | line:7 | TemperatureReading | Valid | celsius=-38.9; epoch=2254787400; module=T-EXT; sensor=T-EXT; temp_c=-38.9 |
| 2041-06-14T01:55:00Z | temperatura.csv | line:8 | TemperatureReading | Valid | celsius=2.9; epoch=2254787700; module=T-ALM; sensor=T-ALM; temp_c=2.9 |
| 2041-06-14T01:55:00Z | temperatura.csv | line:9 | TemperatureReading | Valid | celsius=-39.0; epoch=2254787700; module=T-EXT; sensor=T-EXT; temp_c=-39.0 |
| 2041-06-14T02:00:00Z | radio.txt | line:6 | RadioMessage | Valid | canonical_person_id=JS-01; identity_as_recorded=Okafor; label=Okafor; message=Okafor, ¿me copias? Sigo sin luz aquí en radio.; speaker=Okafor; timestamp_utc=2041-06-14T02:00:00Z |
| 2041-06-14T02:00:00Z | temperatura.csv | line:10 | TemperatureReading | Valid | celsius=-6.3; epoch=2254788000; module=T-ALM; sensor=T-ALM; temp_c=-6.3 |
| 2041-06-14T02:00:00Z | temperatura.csv | line:11 | TemperatureReading | Valid | celsius=-39.1; epoch=2254788000; module=T-EXT; sensor=T-EXT; temp_c=-39.1 |
| 2041-06-14T02:10:00Z | temperatura.csv | line:12 | TemperatureReading | Valid | celsius=-7.1; epoch=2254788600; module=T-ALM; sensor=T-ALM; temp_c=-7.1 |
| 2041-06-14T02:10:00Z | temperatura.csv | line:13 | TemperatureReading | Valid | celsius=-39.3; epoch=2254788600; module=T-EXT; sensor=T-EXT; temp_c=-39.3 |
| 2041-06-14T02:15:00Z | energia.json | record:3 | EnergyReading | Valid | timestamp_utc=2041-06-14T02:15:00Z; tipo=restablecido; ts=2041-06-14T02:15:00 |
| 2041-06-14T02:18:10Z | tarjetas.csv | line:10 | CardRead | Valid | canonical_person_id=DV-02; card_id=DV-02; desde=DOR; fecha_hora=2041-06-14T02:18:10; hacia=LAB-A; identity_as_recorded=DV-02; puerta=P2; reader_id=P2; resultado=OK; tarjeta=DV-02; timestamp_utc=2041-06-14T02:18:10Z |
| 2041-06-14T02:20:00Z | energia.json | record:4 | EnergyReading | Valid | consumo_kw_ALM=0.4; consumo_kw_COM=2.3; consumo_kw_DOR=1.2; consumo_kw_GEN=4.8; consumo_kw_LAB-A=0.6; consumo_kw_LAB-B=0.9; consumo_kw_RAD=1.3; timestamp_utc=2041-06-14T02:20:00Z; tipo=lectura; ts=2041-06-14T02:20:00 |
| 2041-06-14T02:20:00Z | presencia.csv | line:10 | PresenceReading | Valid | count=1; hora=02.20; module=COM; modulo=COM; personas=1; timestamp_utc=2041-06-14T02:20:00Z |
| 2041-06-14T02:20:00Z | presencia.csv | line:11 | PresenceReading | Valid | count=1; hora=02.20; module=DOR; modulo=DOR; personas=1; timestamp_utc=2041-06-14T02:20:00Z |
| 2041-06-14T02:20:00Z | presencia.csv | line:12 | PresenceReading | Valid | count=1; hora=02.20; module=LAB-A; modulo=LAB-A; personas=1; timestamp_utc=2041-06-14T02:20:00Z |
| 2041-06-14T02:20:00Z | presencia.csv | line:13 | PresenceReading | Valid | count=0; hora=02.20; module=LAB-B; modulo=LAB-B; personas=0; timestamp_utc=2041-06-14T02:20:00Z |
| 2041-06-14T02:20:00Z | presencia.csv | line:14 | PresenceReading | Valid | count=0; hora=02.20; module=GEN; modulo=GEN; personas=0; timestamp_utc=2041-06-14T02:20:00Z |
| 2041-06-14T02:20:00Z | presencia.csv | line:15 | PresenceReading | Valid | count=2; hora=02.20; module=RAD; modulo=RAD; personas=2; timestamp_utc=2041-06-14T02:20:00Z |
| 2041-06-14T02:20:00Z | temperatura.csv | line:14 | TemperatureReading | Valid | celsius=-7.4; epoch=2254789200; module=T-ALM; sensor=T-ALM; temp_c=-7.4 |
| 2041-06-14T02:22:36Z | tarjetas.csv | line:11 | CardRead | Valid | canonical_person_id=DV-02; card_id=DV-02; desde=LAB-A; fecha_hora=2041-06-14T02:22:36; hacia=LAB-B; identity_as_recorded=DV-02; puerta=P3; reader_id=P3; resultado=OK; tarjeta=DV-02; timestamp_utc=2041-06-14T02:22:36Z |
| 2041-06-14T02:23:00Z | radio.txt | line:7 | RadioMessage | Ambiguous | identity_as_recorded=Jefe; identity_resolution=unresolved; label=Jefe; message=Volvió la energía. ¿Alguien ha visto a Irene?; speaker=Jefe; timestamp_utc=2041-06-14T02:23:00Z |
| 2041-06-14T02:24:00Z | radio.txt | line:8 | RadioMessage | Valid | canonical_person_id=MR-03; identity_as_recorded=Marta Ruiz; label=Marta Ruiz; message=La dejé en generadores a la una y media. Estaba bien.; speaker=Marta Ruiz; timestamp_utc=2041-06-14T02:24:00Z |
| 2041-06-14T02:30:12Z | tarjetas.csv | line:12 | CardRead | Valid | canonical_person_id=AK-05; card_id=AK-05; desde=DOR; fecha_hora=2041-06-14T02:30:12; hacia=LAB-A; identity_as_recorded=AK-05; puerta=P2; reader_id=P2; resultado=OK; tarjeta=AK-05; timestamp_utc=2041-06-14T02:30:12Z |
| 2041-06-14T02:31:00Z | radio.txt | line:9 | RadioMessage | Valid | canonical_person_id=LP-04; identity_as_recorded=Luka; label=Luka; message=Durante el corte escuché la puerta exterior. Pensé que era el viento.; speaker=Luka; timestamp_utc=2041-06-14T02:31:00Z |
| 2041-06-14T02:40:05Z | tarjetas.csv | line:13 | CardRead | Valid | canonical_person_id=DV-02; card_id=DV-02; desde=LAB-B; fecha_hora=2041-06-14T02:40:05; hacia=GEN; identity_as_recorded=DV-02; puerta=P4; reader_id=P4; resultado=DENEGADO; tarjeta=DV-02; timestamp_utc=2041-06-14T02:40:05Z |
| 2041-06-14T02:41:20Z | tarjetas.csv | line:14 | CardRead | Valid | canonical_person_id=DV-02; card_id=DV-02; desde=LAB-B; fecha_hora=2041-06-14T02:41:20; hacia=LAB-A; identity_as_recorded=DV-02; puerta=P3; reader_id=P3; resultado=OK; tarjeta=DV-02; timestamp_utc=2041-06-14T02:41:20Z |
| sin hora | bitacora.txt | line:3 | LogEntry | Unparsed | message=12/06 - Día 4. Petrov dice que perdió su tarjeta de acceso. Le haré una nueva cuando pase la tormenta. |
| sin hora | bitacora.txt | line:4 | LogEntry | Unparsed | message=13/06 - Día 5. La doctora Valcárcel insiste otra vez en salir a revisar la antena del sur. Le dije que no hasta que pase la tormenta. |
| sin hora | bitacora.txt | line:5 | LogEntry | Unparsed | message=14/06 - Día 6, 01:50 aprox. Sin luz otra vez. Escribo con linterna en el comedor. Kimura con fiebre, el doc está con ella. |
| sin hora | bitacora.txt | line:6 | LogEntry | Unparsed | message=14/06 - Día 6, 03:00. Irene no aparece. Revisamos todos los módulos. La puerta exterior estaba cerrada, pero el almacén estaba helado. |
| sin hora | estacion.csv | line:2 | ReferenceRecord | Valid | lector_tarjeta=no; modulo_1=COM; modulo_2=DOR; puerta=P1 |
| sin hora | estacion.csv | line:3 | ReferenceRecord | Valid | lector_tarjeta=si; modulo_1=DOR; modulo_2=LAB-A; puerta=P2 |
| sin hora | estacion.csv | line:4 | ReferenceRecord | Valid | lector_tarjeta=si; modulo_1=LAB-A; modulo_2=LAB-B; puerta=P3 |
| sin hora | estacion.csv | line:5 | ReferenceRecord | Valid | lector_tarjeta=si; modulo_1=LAB-B; modulo_2=GEN; puerta=P4 |
| sin hora | estacion.csv | line:6 | ReferenceRecord | Valid | lector_tarjeta=si; modulo_1=GEN; modulo_2=RAD; puerta=P5 |
| sin hora | estacion.csv | line:7 | ReferenceRecord | Valid | lector_tarjeta=no; modulo_1=RAD; modulo_2=COM; puerta=P6 |
| sin hora | estacion.csv | line:8 | ReferenceRecord | Valid | lector_tarjeta=si; modulo_1=GEN; modulo_2=ALM; puerta=P7 |
| sin hora | estacion.csv | line:9 | ReferenceRecord | Invalid |  |
| sin hora | personal.csv | line:2 | ReferenceRecord | Valid | accesos=P2 P3 P4 P5 P7 P8; cargo=Jefe de estación; nombre=Tomás Okafor; tarjeta=JS-01 |
| sin hora | personal.csv | line:3 | ReferenceRecord | Valid | accesos=P2 P3 P4 P5 P7; cargo=Médico; nombre=Daniel Vidal; tarjeta=DV-02 |
| sin hora | personal.csv | line:4 | ReferenceRecord | Valid | accesos=P2 P4 P5 P7; cargo=Ingeniera eléctrica; nombre=Marta Ruiz; tarjeta=MR-03 |
| sin hora | personal.csv | line:5 | ReferenceRecord | Valid | accesos=P2 P5 P7; cargo=Radiooperador; nombre=Lucas Petrov; tarjeta=LP-04 |
| sin hora | personal.csv | line:6 | ReferenceRecord | Valid | accesos=P2 P3; cargo=Bióloga; nombre=Aiko Kimura; tarjeta=AK-05 |
| sin hora | personal.csv | line:7 | ReferenceRecord | Invalid |  |
| sin hora | presencia.csv | line:16 | PresenceReading | Invalid |  |
| sin hora | tarjetas.csv | line:15 | CardRead | Invalid |  |
| sin hora | tarjetas.csv | line:8 | CardRead | Invalid | desde=DOR; fecha_hora=2041-06-14T01:43:12; puerta=P2; tarjeta=AK-05 |
| sin hora | temperatura.csv | line:15 | TemperatureReading | Invalid |  |

## Diagnósticos

- **tarjetas.csv#6** (tarjetas.csv:line:6): 
  - DUPLICATE_RECORD: Registro idéntico al evento tarjetas.csv#5; ambos se conservan.
- **radio.txt#7** (radio.txt:line:7): 
  - IDENTITY_UNRESOLVED: El hablante no se asigna a una persona de referencia.
- **bitacora.txt#3** (bitacora.txt:line:3): 
  - TIME_APPROXIMATE_OR_MISSING: La bitácora manuscrita no fija una hora exacta; se conserva sin asignar un instante.
- **bitacora.txt#4** (bitacora.txt:line:4): 
  - TIME_APPROXIMATE_OR_MISSING: La bitácora manuscrita no fija una hora exacta; se conserva sin asignar un instante.
- **bitacora.txt#5** (bitacora.txt:line:5): 
  - TIME_APPROXIMATE_OR_MISSING: La bitácora manuscrita no fija una hora exacta; se conserva sin asignar un instante.
- **bitacora.txt#6** (bitacora.txt:line:6): 
  - TIME_APPROXIMATE_OR_MISSING: La bitácora manuscrita no fija una hora exacta; se conserva sin asignar un instante.
- **estacion.csv#9** (estacion.csv:line:9): 
  - CSV_PARSE: "delimited" (line 1, column 14):
unexpected '\r'
expecting "," or end of input
- **personal.csv#7** (personal.csv:line:7): 
  - CSV_PARSE: "delimited" (line 1, column 42):
unexpected '\r'
expecting "," or end of input
- **presencia.csv#16** (presencia.csv:line:16): 
  - CSV_PARSE: "delimited" (line 1, column 12):
unexpected '\r'
expecting ";" or end of input
- **tarjetas.csv#15** (tarjetas.csv:line:15): 
  - CSV_PARSE: "delimited" (line 1, column 40):
unexpected '\r'
expecting "," or end of input
- **tarjetas.csv#8** (tarjetas.csv:line:8): 
  - CSV_COLUMN_COUNT: La cantidad de campos no coincide con el encabezado.
- **temperatura.csv#15** (temperatura.csv:line:15): 
  - CSV_PARSE: "delimited" (line 1, column 23):
unexpected '\r'
expecting "," or end of input

## Consultas y respuestas

No se recibieron respuestas de consultas para esta ejecución.
