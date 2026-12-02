param(
  [Parameter(Position = 0)][string]$DataDirectory = 'data/demo',
  [Parameter(Position = 1)][string]$ReportOutput = 'report.md',
  [Parameter(Position = 2)][string]$EventsOutput = 'events.jsonl'
)
$ErrorActionPreference = 'Stop'
$packageRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $packageRoot
New-Item -ItemType Directory -Force -Path .build\app | Out-Null
ghc -Wall -Wcompat -Werror -isrc -iapp -outputdir .build\app app\Main.hs -o .build\app\halley7.exe
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& .build\app\halley7.exe $DataDirectory $ReportOutput $EventsOutput
