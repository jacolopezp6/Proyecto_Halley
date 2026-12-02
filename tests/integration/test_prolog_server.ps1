param(
  [string]$Swipl = 'C:\Program Files\swipl\bin\swipl.exe',
  [string]$Python = 'python'
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path))
$server = Join-Path $project 'src\prolog\server.pl'
$recordScript = Join-Path $project 'scripts\record_query.py'
$initScript = Join-Path $project 'scripts\init_db.py'
$syncScript = Join-Path $project 'scripts\sync_db.py'
$caseScript = Join-Path $project 'scripts\build_case.py'
$readQueryScript = Join-Path $project 'scripts\read_query.py'
$tempId = [guid]::NewGuid().ToString('N')
$testRoot = Join-Path $env:TEMP "halley-integration-$tempId"
New-Item -ItemType Directory -Force -Path $testRoot | Out-Null
$correctionFile = Join-Path $testRoot 'correction.json'
$db = Join-Path $testRoot 'test.sqlite'
$originalCase = Join-Path $testRoot 'original.json'
$correctedCase = Join-Path $testRoot 'corrected.json'
$originalOut = Join-Path $testRoot 'original.out.log'
$originalErr = Join-Path $testRoot 'original.err.log'
$correctedOut = Join-Path $testRoot 'corrected.out.log'
$correctedErr = Join-Path $testRoot 'corrected.err.log'
$processes = [System.Collections.Generic.List[System.Diagnostics.Process]]::new()
$previousPythonEnv = $env:HALLEY_PYTHON
$env:HALLEY_PYTHON = $Python

function Get-FreeTcpPort {
  $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
  $listener.Start()
  try { return ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port }
  finally { $listener.Stop() }
}

function Start-HalleyServer([string]$casePath, [int]$port, [string]$outLog, [string]$errLog) {
  $args = @('-q','-s',"`"$server`"",'--',"`"$casePath`"",[string]$port,"`"$db`"","`"$recordScript`"")
  $proc = Start-Process -FilePath $Swipl -ArgumentList $args -WorkingDirectory $project -RedirectStandardOutput $outLog -RedirectStandardError $errLog -WindowStyle Hidden -PassThru
  $base = "http://127.0.0.1:$port"
  $health = $null
  for ($attempt = 0; $attempt -lt 40 -and -not $health; $attempt++) {
    try {
      $candidate = Invoke-RestMethod -Uri "$base/health" -TimeoutSec 1
      if ($candidate.status -eq 'ok' -and $candidate.dataset_version) { $health = $candidate }
      else { Start-Sleep -Milliseconds 200 }
    } catch { Start-Sleep -Milliseconds 200 }
    $proc.Refresh()
    if ($proc.HasExited) {
      $details = @((Get-Content $outLog, $errLog -ErrorAction SilentlyContinue) -join "`n") -join "`n"
      throw "Prolog terminó con código $($proc.ExitCode). $details"
    }
  }
  if (-not $health) { throw "Prolog no inició en el puerto $port." }
  $processes.Add($proc)
  return $base
}

try {
  & $Python $initScript --db $db
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo inicializar la BD temporal.' }
  & $Python $caseScript --view original --output $originalCase
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo construir el snapshot original.' }
  & $Python $syncScript --db $db --case $originalCase
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo guardar el snapshot original en SQLite.' }

  $originalPort = Get-FreeTcpPort
  do { $correctedPort = Get-FreeTcpPort } while ($correctedPort -eq $originalPort)
  $originalBase = Start-HalleyServer $originalCase $originalPort $originalOut $originalErr
  $queryOriginal = "Q-ORIGINAL-$tempId"
  $body = @{
    query_id = $queryOriginal
    query_type = 'route_feasible'
    question = '¿Es posible llegar de COM a LAB-B en seis minutos?'
    params = @{ from = 'COM'; to = 'LAB-B'; available_minutes = 6 }
  } | ConvertTo-Json -Depth 8
  $answer = Invoke-RestMethod -Uri "$originalBase/v1/queries" -Method Post -ContentType 'application/json; charset=utf-8' -Body $body
  if ($answer.status -ne 'possible' -or $answer.evidence_ids.Count -ne 3 -or $answer.evidence_view -ne 'original') { throw "Respuesta original inesperada: $($answer | ConvertTo-Json -Compress)" }
  $savedOriginal = & $Python $readQueryScript $queryOriginal --db $db | ConvertFrom-Json
  if ($savedOriginal.response.dataset_version -ne $answer.dataset_version -or $savedOriginal.evidence_view -ne 'original') { throw 'La respuesta original no se pudo reconstruir desde SQLite.' }

  Set-Content -LiteralPath $correctionFile -Value '{"timestamp_epoch":2254781584}' -Encoding utf8
  & $Python (Join-Path $project 'scripts\record_correction.py') --db $db --event-id 'tarjetas.csv#2' --patch-file $correctionFile --reason 'Prueba temporal del cambio de vista' --author 'integration-test'
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo guardar la corrección temporal.' }
  & $Python $caseScript --view corrected --db $db --output $correctedCase
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo construir la vista corregida.' }
  $correctedBase = Start-HalleyServer $correctedCase $correctedPort $correctedOut $correctedErr
  $queryCorrected = "Q-CORRECTED-$tempId"
  $body = @{
    query_id = $queryCorrected
    query_type = 'route_feasible'
    question = '¿Se puede recorrer la ruta con la vista corregida?'
    evidence_view = 'corrected'
    params = @{ from = 'COM'; to = 'LAB-B'; available_minutes = 6 }
  } | ConvertTo-Json -Depth 8
  $answerCorrected = Invoke-RestMethod -Uri "$correctedBase/v1/queries" -Method Post -ContentType 'application/json; charset=utf-8' -Body $body
  if ($answerCorrected.status -ne 'possible' -or $answerCorrected.evidence_view -ne 'corrected' -or $answerCorrected.dataset_version -eq $answer.dataset_version) { throw 'La vista corregida no creó una versión distinta.' }
  $savedCorrected = & $Python $readQueryScript $queryCorrected --db $db | ConvertFrom-Json
  if ($savedCorrected.response.dataset_version -ne $answerCorrected.dataset_version -or $savedCorrected.evidence_view -ne 'corrected') { throw 'La respuesta corregida no se pudo reconstruir desde SQLite.' }

  Write-Output "Prolog/SQLite integration passed: original + corrected views, query history and durable evidence version $($answerCorrected.dataset_version)."
} finally {
  foreach ($proc in $processes) { if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force } }
  if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
  $env:HALLEY_PYTHON = $previousPythonEnv
}
