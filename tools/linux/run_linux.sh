#!/bin/bash
# Runs the demo's unattended autotest on Linux and prints its log.
#   bash tools/linux/run_linux.sh <folder with the Linux build: the program GMRuntimeAtlas and assets/> [seconds=300]
# Build it in GameMaker (Create Executable, as a zip) or with Igor, and unpack it. It needs a desktop: the game opens a window.
# The log and the pictures are left in ~/.config/GMRuntimeAtlas.
D="${1:?folder of the build}"; SAVE="$HOME/.config/GMRuntimeAtlas"
rm -f "$SAVE"/gmruntimeatlas_autotest_*
cd "$D" || exit 2
export DISPLAY="${DISPLAY:-:0}"
GMRUNTIMEATLAS_AUTOTEST=1 LD_LIBRARY_PATH="$PWD/assets:/opt/gmrunner-libs:$LD_LIBRARY_PATH" timeout -k 5 "${2:-300}" ./GMRuntimeAtlas > "$SAVE.runner.log" 2>&1 </dev/null
echo "exit code: $?"
cat "$SAVE/gmruntimeatlas_autotest_log.txt"
grep -q "RESULT=PASS" "$SAVE/gmruntimeatlas_autotest_log.txt"
