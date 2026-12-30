#!/bin/zsh
set -eu
cd "$(dirname "$0")"
compiler="${LOVE_COMPILER:-lovec}"
export BUILD_DIR="${BUILD_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lovelyclipboard.XXXXXX")}"
export BLOOD_CC="$PWD/clang-sonoma" MACOSX_DEPLOYMENT_TARGET=14.0 BLOOD_JOBS=4
export BLOOD_DB="$BUILD_DIR/db" BLOOD_CACHE_DIR="$BUILD_DIR/cache"
out="${OUTPUT_DIR:-$PWD/..}"
app="$BUILD_DIR/LovelyClipboard.app"
bin="$app/Contents/MacOS/LovelyClipboard"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$out"
if [[ ${1:-} == test ]]; then exec "$compiler" test clip --offline; fi
if [[ ${1:-} == check ]]; then exec "$compiler" check clip --offline; fi
"$compiler" build clip.main --offline --release --opt 2 -o "$bin"
mv "$bin.love-map.json" "$PWD/LovelyClipboard.love-map.json"
cp Info.plist "$app/Contents/"
cp LICENSE Maccy-LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt "$app/Contents/Resources/"
if [[ -f LovelyClipboard.icns ]]; then cp LovelyClipboard.icns "$app/Contents/Resources/"; fi
strip -x "$bin"
if [[ -n ${SIGN_ID:-} ]]; then
  codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$app"
else
  codesign --force --options runtime --timestamp=none --sign - "$app"
fi
codesign --verify --strict --deep "$app"
ditto "$app" "$out/LovelyClipboard.app"
codesign --verify --strict --deep "$out/LovelyClipboard.app"
