#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
compiler="${LOVE_COMPILER:-lovec}"
export BUILD_DIR="${BUILD_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/lovely-ports.XXXXXX")}"
export BLOOD_JOBS=4 BLOOD_CPU=generic
export BLOOD_DB="$BUILD_DIR/db-$1" BLOOD_CACHE_DIR="$BUILD_DIR/cache-$1"
out="${OUTPUT_DIR:-$PWD/..}"
mkdir -p "$BUILD_DIR/$1" "$out"
project="$BUILD_DIR/$1/project"
mkdir -p "$project/desktop"
echo 'Workspace { members: ["desktop"] }' > "$project/workspace.blood"
cp desktop/{main,package}.blood "$project/desktop/"
if [[ "$1" == windows-x64 ]]; then cp desktop/windows.blood "$project/desktop/platform.blood"; else cp desktop/linux.blood "$project/desktop/platform.blood"; fi
cd "$project"
export ZIG_GLOBAL_CACHE_DIR="$BUILD_DIR/zig-global" ZIG_LOCAL_CACHE_DIR="$BUILD_DIR/zig-local"
clang="${LOVE_CLANG:-/opt/homebrew/opt/llvm@20/bin/clang}"
"$compiler" build desktop.main --offline --target "$1" --emit ir -o "$BUILD_DIR/$1/ir"
cd "$BUILD_DIR/$1"
mkdir -p objects
cd objects
objects=()
for source in ../ir/*.ll; do objects+=("${source:t:r}.o"); done
if [[ "$1" == windows-x64 ]]; then
  "$clang" -target x86_64-pc-windows-msvc -Wno-override-module -O2 -c -x ir ../ir/*.ll
  x86_64-w64-mingw32-gcc -s -mwindows -o "$out/LovelyClipboard.exe" "${objects[@]}" -lsynchronization -lws2_32 -ladvapi32 -lbcrypt -luserenv -lntdll -lgdi32 -luser32 -Wl,--defsym,__chkstk=___chkstk_ms -Wl,--defsym,blood_restore_abnormal_exit=__blood_default_blood_restore_abnormal_exit -Wl,--defsym,blood_restore_abnormal_exit_async=__blood_default_blood_restore_abnormal_exit_async
else
  cpu=x86_64
  if [[ "$1" == linux-arm64 ]]; then cpu=aarch64; fi
  "$clang" -target "$cpu-unknown-linux-gnu" -Wno-override-module -O2 -c -x ir ../ir/*.ll
  zig cc -target "$cpu-linux-gnu.2.34" -s "${objects[@]}" -ldl -lpthread -lm -o "$out/LovelyClipboard-$1"
fi
