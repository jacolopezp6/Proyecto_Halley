#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")"
data_dir="${1:-data/demo}"
report_path="${2:-report.md}"
events_path="${3:-events.jsonl}"
mkdir -p .build/app
ghc -Wall -Wcompat -Werror -isrc -iapp -outputdir .build/app app/Main.hs -o .build/app/halley7
./.build/app/halley7 "$data_dir" "$report_path" "$events_path"
