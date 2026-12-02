param(
  [string]$Endpoint = 'http://127.0.0.1:8082/v1/events',
  [int]$Count = 6,
  [int]$IntervalMs = 500
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root
New-Item -ItemType Directory -Force -Path .build | Out-Null
javac --add-modules jdk.httpserver -encoding UTF-8 -d .build HalleyLiveServer.java HalleyLiveSimulator.java
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
java --add-modules jdk.httpserver -cp .build HalleyLiveSimulator $Endpoint $Count $IntervalMs
exit $LASTEXITCODE
