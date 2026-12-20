#!/bin/bash
# The demo's own comparison (separate sprites or the atlas) in headless Edge: full speed, then with the CPU slowed 4 times.
#   bash tests/measure/run_library_web.sh <site folder of the demo> <output folder>
# Frame times on a busy computer mean nothing: run it alone.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# At full speed the browser keeps to 60 pictures a second: without that limit it was too busy to load the game.
for CPU in ${3:-1 4}; do
  echo "=== browser, CPU slowed $CPU times"
  node "$ROOT/tools/web_run.mjs" "$1" "$2/library$CPU" --query atlas_measure=1 --until "MEASURE: DONE" --cpu $CPU $([ $CPU = 1 ] || echo --uncapped) --timeout 420 | grep -v "Loaded\|Loading"
done
