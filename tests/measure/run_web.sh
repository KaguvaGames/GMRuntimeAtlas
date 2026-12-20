#!/bin/bash
# Builds the measurement project for HTML5 and runs it in headless Edge, at full speed and with the CPU slowed 4 times,
# one after the other. Needs Node.js 22 or newer and Edge on this computer.
#   bash tests/measure/run_web.sh [work folder] [nobuild]
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK="${1:-$(cd "$(dirname "$0")/../.." && pwd)/output/webmeasure}"
if [ "$2" != nobuild ]; then
  powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$ROOT/tools/build_web.ps1")" -Project "$(cygpath -w "$ROOT/tests/measure/project")" -Work "$(cygpath -w "$WORK")"
fi
[ -f "$WORK/site/index.html" ] || { echo "NO SITE"; exit 1; }
for CPU in 1 4; do
  echo "=== browser, CPU slowed $CPU times"
  node "$ROOT/tools/web_run.mjs" "$WORK/site" "$WORK/run$CPU" --until DONE --cpu $CPU --uncapped --timeout 260
  echo "exit code $?"
done
