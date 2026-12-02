param(
  [string]$Swipl = 'C:\Program Files\swipl\bin\swipl.exe',
  [string]$Python = 'python',
  [ValidateSet('original','corrected')][string]$EvidenceView = 'original'
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
Set-Location $root
$previousPythonEnv = $env:HALLEY_PYTHON
$env:HALLEY_PYTHON = $Python

foreach ($tool in @('ghc', 'javac', 'java')) {
  if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "No se encuentra $tool en PATH." }
}
if (-not (Get-Command $Python -ErrorAction SilentlyContinue) -and -not (Test-Path $Python)) { throw "No se encuentra Python: $Python" }
if (-not (Test-Path $Swipl)) { throw "No se encuentra SWI-Prolog: $Swipl" }

Write-Host '[1/6] Analizando fuentes y spool persistente con Haskell...'
& (Join-Path $root 'src\haskell\run.ps1') '..\..\data' '..\..\data\live\report.md' '..\..\data\live\normalized-events.jsonl'
if ($LASTEXITCODE -ne 0) { throw "Haskell terminó con código $LASTEXITCODE." }

Write-Host '[2/6] Construyendo snapshot original para guardar la evidencia...'
& $Python (Join-Path $root 'scripts\build_case.py') --view original
if ($LASTEXITCODE -ne 0) { throw "build_case.py terminó con código $LASTEXITCODE." }

Write-Host '[3/6] Inicializando y verificando custodia SQLite...'
& $Python (Join-Path $root 'scripts\init_db.py') --db (Join-Path $root 'data\halley7.sqlite')
if ($LASTEXITCODE -ne 0) { throw "init_db.py terminó con código $LASTEXITCODE." }
& $Python (Join-Path $root 'scripts\sync_db.py') --db (Join-Path $root 'data\halley7.sqlite')
if ($LASTEXITCODE -ne 0) { throw "sync_db.py terminó con código $LASTEXITCODE." }
& $Python (Join-Path $root 'scripts\verify_db.py') --db (Join-Path $root 'data\halley7.sqlite')
if ($LASTEXITCODE -ne 0) { throw "verify_db.py terminó con código $LASTEXITCODE." }

Write-Host "[4/6] Construyendo vista de evidencia: $EvidenceView..."
& $Python (Join-Path $root 'scripts\build_case.py') --view $EvidenceView --db (Join-Path $root 'data\halley7.sqlite')
if ($LASTEXITCODE -ne 0) { throw "No se pudo construir la vista $EvidenceView." }

Write-Host '[5/6] Compilando receptor Java...'
$javaDir = Join-Path $root 'src\java'
$classes = Join-Path $javaDir '.build'
New-Item -ItemType Directory -Force -Path $classes | Out-Null
Push-Location $javaDir
try { javac --add-modules jdk.httpserver -encoding UTF-8 -d $classes 'HalleyLiveServer.java' 'HalleyLiveSimulator.java' }
finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw "javac terminó con código $LASTEXITCODE." }

Write-Host '[6/6] Iniciando APIs locales...'
$prologOut = Join-Path $env:TEMP 'halley-prolog.out.log'
$prologErr = Join-Path $env:TEMP 'halley-prolog.err.log'
$javaOut = Join-Path $env:TEMP 'halley-java.out.log'
$javaErr = Join-Path $env:TEMP 'halley-java.err.log'
$caseFile = Join-Path $root 'data\live\case.json'
$serverFile = Join-Path $root 'src\prolog\server.pl'
$dbFile = Join-Path $root 'data\halley7.sqlite'
$queryLogScript = Join-Path $root 'scripts\record_query.py'
$spoolFile = Join-Path $root 'data\live\events.jsonl'
$prolog = $null
$java = $null
try {
  $prolog = Start-Process -FilePath $Swipl -ArgumentList @('-q','-s',"`"$serverFile`"",'--',"`"$caseFile`"",'8081',"`"$dbFile`"", "`"$queryLogScript`"") -WorkingDirectory $root -RedirectStandardOutput $prologOut -RedirectStandardError $prologErr -WindowStyle Hidden -PassThru
  $java = Start-Process -FilePath 'java' -ArgumentList @('--add-modules','jdk.httpserver','-cp',"`"$classes`"",'HalleyLiveServer','8082',"`"$spoolFile`"") -WorkingDirectory $root -RedirectStandardOutput $javaOut -RedirectStandardError $javaErr -WindowStyle Hidden -PassThru
  $deadline = (Get-Date).AddSeconds(20)
  $ready = @{ prolog = $false; java = $false }
  while ((Get-Date) -lt $deadline -and (-not $ready.prolog -or -not $ready.java)) {
    $prologLog = (Get-Content $prologOut -Raw -ErrorAction SilentlyContinue)
    $javaLog = (Get-Content $javaOut -Raw -ErrorAction SilentlyContinue)
    $ready.prolog = $prologLog -match 'query service listening'
    $ready.java = $javaLog -match 'live receiver listening'
    if ($prolog.HasExited -or $java.HasExited) { throw 'Un servicio terminó durante el arranque. Revisa los logs halley-*.log en TEMP.' }
    Start-Sleep -Milliseconds 300
  }
  if (-not $ready.prolog -or -not $ready.java) { throw 'Los servicios no anunciaron el arranque en 20 segundos. Revisa los logs halley-*.log en TEMP.' }
  Write-Host 'Listo: Prolog http://127.0.0.1:8081 | Java http://127.0.0.1:8082 | SQLite data\halley7.sqlite'
  Write-Host 'Las consultas Prolog se guardan en SQLite. Carga HalleyInvestigator.st en Pharo para iniciar investigadores Smalltalk.'
  Write-Host 'Ctrl+C detiene los dos servicios.'
  while ($true) {
    Start-Sleep -Seconds 2
    if ($prolog.HasExited -or $java.HasExited) { throw 'Un servicio se detuvo. Revisa los logs halley-*.log en TEMP.' }
  }
}
finally {
  foreach ($process in @($prolog, $java)) {
    if ($null -ne $process) {
      $process.Refresh()
      if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
    }
  }
  $env:HALLEY_PYTHON = $previousPythonEnv
}
