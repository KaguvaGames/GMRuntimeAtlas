#!/bin/bash
# Builds the GMRuntimeAtlas demo app for the iOS simulator, without signing.
#     [AUTOTEST=1] bash tools/mac/ios_build.sh [work folder]
# AUTOTEST=1 makes the app that tests itself; tools/mac/ios_sim.sh runs it.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK="${1:-/tmp/gmruntimeatlas_ios}"
export PATH="$HOME/tools/bin:$PATH"
RT=$(ls -d /Users/Shared/GameMakerStudio2/Cache/runtimes/runtime-* | sort -V | tail -1)
IGOR="$RT/bin/igor/osx/arm64/Igor"
UF=$(dirname "$(ls -t "$HOME/Library/Application Support/GameMakerStudio2"/*/licence.plist | head -1)")
OUT="$WORK/out"
rm -rf "$WORK"; mkdir -p "$WORK/proj" "$OUT"

echo "== igor ($(basename "$RT"))"
# build a copy of the project, never the repo folder (Igor writes beside it)
cp -R "$ROOT/source/GMRuntimeAtlas_gml/." "$WORK/proj/"
[ -n "${AUTOTEST:-}" ] && sed -i '' 's/ATLAS_AUTOTEST false/ATLAS_AUTOTEST true/' "$WORK/proj/scripts/scr_atlas_autotest/scr_atlas_autotest.gml"
(cd "$WORK" && "$IGOR" -j=8 "--project=$WORK/proj/GMRuntimeAtlas.yyp" --config=Default "--rp=$RT" "--uf=$UF" \
    "--cache=$WORK/cache" "--temp=$WORK/temp" "--of=$WORK/bin/game.ios" "--tf=$WORK/bin/GMRuntimeAtlas.ipa" -r=VM -- ios Package \
    > "$OUT/igor.log" 2>&1)
XP="$WORK/bin/GMRuntimeAtlas"
[ -d "$XP/GMRuntimeAtlas.xcodeproj" ] || { echo "IGOR MADE NO XCODE PROJECT"; grep -iE "error" "$OUT/igor.log" | head -20; exit 1; }

echo "== xcodebuild (simulator, no signing)"
# Xcode 27 builds the simulator from iOS 15; the game's own minimum (options_ios) is 15.0 too
(cd "$XP" && xcodebuild -project GMRuntimeAtlas.xcodeproj -scheme GMRuntimeAtlas -configuration Release -sdk iphonesimulator \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$WORK/dd" CODE_SIGNING_ALLOWED=NO \
    IPHONEOS_DEPLOYMENT_TARGET=15.0 build > "$OUT/xcodebuild.log" 2>&1)
APP="$WORK/dd/Build/Products/Release-iphonesimulator/GMRuntimeAtlas.app"
if ! grep -q "BUILD SUCCEEDED" "$OUT/xcodebuild.log"; then
    echo "XCODEBUILD FAILED"; grep -E "error:|Undefined symbols|referenced from" "$OUT/xcodebuild.log" | sort -u | head -30; exit 1
fi
echo "build ok"

echo "app: $APP"
lipo -info "$APP/GMRuntimeAtlas"
echo "output: $OUT"
