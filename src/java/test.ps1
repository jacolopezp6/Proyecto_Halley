$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root
New-Item -ItemType Directory -Force -Path .build | Out-Null
javac --add-modules jdk.httpserver -encoding UTF-8 -d .build HalleyLiveServer.java HalleyLiveSimulator.java HalleyLiveServerTest.java
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
java --add-modules jdk.httpserver -cp .build HalleyLiveServerTest
exit $LASTEXITCODE
