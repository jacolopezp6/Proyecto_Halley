#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")"
mkdir -p .build/test
ghc -Wall -Wcompat -Werror -isrc -itest -outputdir .build/test test/Spec.hs -o .build/test/halley7-tests
./.build/test/halley7-tests
