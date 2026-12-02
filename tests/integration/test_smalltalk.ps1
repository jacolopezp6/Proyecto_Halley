param(
  [Parameter(Mandatory = $true)][string]$PharoVm,
  [Parameter(Mandatory = $true)][string]$PharoImage,
  [string]$Swipl = 'C:\Program Files\swipl\bin\swipl.exe',
  [string]$Python = 'python',
  [string]$Java = 'java',
  [int]$PrologPort = 18081,
  [int]$JavaPort = 18082
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path))
foreach ($file in @($PharoVm, $PharoImage, $Swipl)) {
  if (-not (Test-Path -LiteralPath $file)) { throw "No se encuentra el archivo requerido: $file" }
}
if (-not (Get-Command $Python -ErrorAction SilentlyContinue) -and -not (Test-Path -LiteralPath $Python)) { throw "No se encuentra Python: $Python" }
foreach ($tool in @('javac')) {
  if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "No se encuentra $tool en PATH." }
}
$ErrorActionPreference = 'Stop'
$temp = Join-Path $env:TEMP "halley-smalltalk-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $temp | Out-Null
$previousPython = $env:HALLEY_PYTHON
$env:HALLEY_PYTHON = $Python
$prolog = $null
$javaProcess = $null
try {
  $imageName = Split-Path -Leaf $PharoImage
  $changesPath = [IO.Path]::ChangeExtension($PharoImage, '.changes')
  if (-not (Test-Path -LiteralPath $changesPath)) { throw "No se encuentra el archivo de cambios de Pharo: $changesPath" }
  $imageCopy = Join-Path $temp $imageName
  Copy-Item -LiteralPath $PharoImage -Destination $imageCopy
  Copy-Item -LiteralPath $changesPath -Destination (Join-Path $temp (Split-Path -Leaf $changesPath))

  $db = Join-Path $temp 'halley.sqlite'
  $case = Join-Path $temp 'case.json'
  $spool = Join-Path $temp 'events.jsonl'
  $classes = Join-Path $temp 'java-classes'
  New-Item -ItemType Directory -Path $classes | Out-Null
  & $Python (Join-Path $project 'scripts\init_db.py') --db $db
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo inicializar la base temporal.' }
  & $Python (Join-Path $project 'scripts\build_case.py') --view original --output $case
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo construir el snapshot temporal.' }
  & $Python (Join-Path $project 'scripts\sync_db.py') --db $db --case $case
  if ($LASTEXITCODE -ne 0) { throw 'No se pudieron sincronizar las fuentes en SQLite.' }

  Push-Location (Join-Path $project 'src\java')
  try { javac --add-modules jdk.httpserver -encoding UTF-8 -d $classes 'HalleyLiveServer.java' 'HalleyLiveSimulator.java' }
  finally { Pop-Location }
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo compilar el receptor Java.' }

  $server = Join-Path $project 'src\prolog\server.pl'
  $recordQuery = Join-Path $project 'scripts\record_query.py'
  $prologOut = Join-Path $temp 'prolog.out.log'
  $prologErr = Join-Path $temp 'prolog.err.log'
  $javaOut = Join-Path $temp 'java.out.log'
  $javaErr = Join-Path $temp 'java.err.log'
  $prolog = Start-Process -FilePath $Swipl -ArgumentList @('-q','-s',("`"$server`""),'--',("`"$case`""),[string]$PrologPort,("`"$db`""),("`"$recordQuery`"")) -WorkingDirectory $project -RedirectStandardOutput $prologOut -RedirectStandardError $prologErr -WindowStyle Hidden -PassThru
  $javaProcess = Start-Process -FilePath $Java -ArgumentList @('--add-modules','jdk.httpserver','-cp',("`"$classes`""),'HalleyLiveServer',[string]$JavaPort,("`"$spool`"")) -WorkingDirectory $project -RedirectStandardOutput $javaOut -RedirectStandardError $javaErr -WindowStyle Hidden -PassThru

  $prologBase = "http://127.0.0.1:$PrologPort"
  $javaBase = "http://127.0.0.1:$JavaPort"
  $ready = $false
  for ($attempt = 0; $attempt -lt 40 -and -not $ready; $attempt++) {
    $prolog.Refresh(); $javaProcess.Refresh()
    if ($prolog.HasExited -or $javaProcess.HasExited) {
      $details = @((Get-Content $prologOut, $prologErr, $javaOut, $javaErr -ErrorAction SilentlyContinue) -join "`n") -join "`n"
      throw "Un servicio temporal no inició. $details"
    }
    try {
      $prologHealth = Invoke-RestMethod -Uri "$prologBase/health" -TimeoutSec 1
      $javaHealth = Invoke-RestMethod -Uri "$javaBase/health" -TimeoutSec 1
      $ready = ($prologHealth.status -eq 'ok' -and $javaHealth.status -eq 'ok')
    } catch { Start-Sleep -Milliseconds 200 }
  }
  if (-not $ready) { throw 'Los servicios temporales no respondieron en 8 segundos.' }

  $eventId = 'SMALLTALK-TEST-' + [guid]::NewGuid().ToString('N')
  $eventBody = @{
    event_id = $eventId; event_type = 'card_read'; source_id = 'integration-test'
    source_record_id = 'test:1'; record_original = 'synthetic integration test'
    validation_status = 'valid'; occurred_at_utc = '2026-12-02T18:00:00Z'
    content = @{ card_id = 'test-card'; reader_id = 'test-reader' }
  } | ConvertTo-Json -Depth 8
  $receipt = Invoke-RestMethod -Uri "$javaBase/v1/events" -Method Post -ContentType 'application/json' -Body $eventBody
  if ($receipt.status -ne 'accepted') { throw 'Java no confirmó la lectura de prueba.' }

  $smalltalkFile = (Resolve-Path (Join-Path $project 'src\smalltalk\HalleyInvestigator.st')).Path.Replace('\', '\\')
  $report = (Join-Path $temp 'case-report.md').Replace('\', '\\')
  $timeline = (Resolve-Path (Join-Path $project 'data\live\report.md')).Path.Replace('\', '\\')
  $expression = "CodeImporter evaluateFileNamed: '$smalltalkFile'. [ | investigators tracker notificationCount | investigators := HalleyInvestigator concurrentRouteDemonstrationAt: '$prologBase'. ((investigators first answers size = 1) and: [ investigators second answers size = 1 ]) ifFalse: [ Smalltalk exit: 2 ]. notificationCount := 0. tracker := investigators first. tracker liveBaseUrl: '$javaBase'. tracker subscribeToLiveEventsMatching: [ :event | (event at: 'event_id') = '$eventId' ] do: [ :event | notificationCount := notificationCount + 1 ]. tracker pollNewLiveEvidence. notificationCount = 1 ifFalse: [ Smalltalk exit: 3 ]. tracker writeReportTo: '$report' asFileReference incorporatingTimelineFrom: '$timeline' asFileReference. Stdio stdout nextPutAll: 'HALLEY_SMALLTALK_INTEGRATION_OK'; lf. Smalltalk exit: 0 ] value"
  Push-Location $temp
  try {
    & $PharoVm --headless $imageCopy --no-default-preferences eval $expression
    if ($LASTEXITCODE -ne 0) { throw "Pharo integration terminó con código $LASTEXITCODE." }
  } finally { Pop-Location }

  $caseReport = Get-Content -LiteralPath (Join-Path $temp 'case-report.md') -Raw
  if ($caseReport -notmatch 'CONSULTAS DE INVESTIGADORES' -or $caseReport -notmatch 'INV-001') { throw 'El informe Smalltalk no contiene las consultas de los investigadores.' }
  $queryCount = & $Python -c "import sqlite3,sys; print(sqlite3.connect(sys.argv[1]).execute('select count(*) from forensic_query').fetchone()[0])" $db
  if ($queryCount.Trim() -ne '2') { throw "SQLite debía guardar dos consultas; se encontraron $queryCount." }
  & $Python (Join-Path $project 'scripts\verify_db.py') --db $db
  if ($LASTEXITCODE -ne 0) { throw 'Falló la verificación de custodia de la base temporal.' }
  Write-Output 'Smalltalk integration passed: concurrent queries, Java live event notification, case report, and SQLite history.'
} finally {
  foreach ($process in @($prolog, $javaProcess)) {
    if ($process) { $process.Refresh(); if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue } }
  }
  $env:HALLEY_PYTHON = $previousPython
  Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
