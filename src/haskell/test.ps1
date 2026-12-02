$ErrorActionPreference = 'Stop'
$packageRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $packageRoot
New-Item -ItemType Directory -Force -Path .build\test | Out-Null
ghc -Wall -Wcompat -Werror -isrc -itest -outputdir .build\test test\Spec.hs -o .build\test\halley7-tests.exe
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& .build\test\halley7-tests.exe
