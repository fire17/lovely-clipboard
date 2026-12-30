#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
compiler="${LOVE_COMPILER:-lovec}"
case "${1:-}" in
  windows-x64|linux-x64|linux-arm64) ;;
  *) print -u2 "Usage: ${0:t} windows-x64 | linux-x64 | linux-arm64"; exit 2 ;;
esac
if ! command -v "$compiler" >/dev/null; then
  print -u2 "Set LOVE_COMPILER to the absolute path of the Love compiler or SDK wrapper."
  exit 1
fi
scratch=""
if [[ -z ${BUILD_DIR:-} ]]; then
  scratch=$(mktemp -d "${TMPDIR:-/tmp}/lovely-ports.XXXXXXXX")
  BUILD_DIR=${scratch:A}
  trap 'rm -rf -- "$BUILD_DIR"' EXIT
fi
export BUILD_DIR=${BUILD_DIR:A}
export BLOOD_JOBS=4 BLOOD_CPU=generic
export BLOOD_DB="$BUILD_DIR/db-$1" BLOOD_CACHE_DIR="$BUILD_DIR/cache-$1"
out="${OUTPUT_DIR:-$PWD/..}"
out=${out:A}
mkdir -p "$BUILD_DIR" "$out"
stage=$(mktemp -d "$BUILD_DIR/$1.XXXXXXXX")
if [[ -z ${scratch:-} ]]; then trap 'rm -rf -- "$stage"' EXIT; fi
project="$stage/project"
mkdir -p "$project/desktop"
echo 'Workspace { members: ["desktop"] }' > "$project/workspace.blood"
cp desktop/{main,package}.blood "$project/desktop/"
if [[ "$1" == windows-x64 ]]; then cp desktop/windows.blood "$project/desktop/platform.blood"; else cp desktop/linux.blood "$project/desktop/platform.blood"; fi
cd "$project"
export ZIG_GLOBAL_CACHE_DIR="$BUILD_DIR/zig-global" ZIG_LOCAL_CACHE_DIR="$BUILD_DIR/zig-local"
clang="${LOVE_CLANG:-/opt/homebrew/opt/llvm@20/bin/clang}"
"$compiler" build desktop.main --offline --target "$1" --emit ir -o "$stage/ir"
cd "$stage"
mkdir -p objects
cd objects
objects=()
for source in ../ir/*.ll; do objects+=("${source:t:r}.o"); done
if [[ "$1" == windows-x64 ]]; then
  # Love emits MSVC /alternatename records. Translate the runtime aliases
  # to GNU ld definitions before compiling the temporary IR with Clang.
  link_args=(-Wl,--defsym,__chkstk=___chkstk_ms)
  for name in blood_restore_abnormal_exit blood_restore_abnormal_exit_async __b2_stage_ids_ptr; do
    def="$name=__blood_default_$name"
    for runtime in ../ir/*-rt.ll(N); do
      if grep -Fq "/alternatename:$def\"" "$runtime"; then
        sed -i '' "s|/alternatename:$def\"|\"|g" "$runtime"
        link_args+=("-Wl,--defsym,$def")
      fi
    done
  done
  "$clang" -target x86_64-pc-windows-msvc -Wno-override-module -O2 -c -x ir ../ir/*.ll
  x86_64-w64-mingw32-gcc -s -mwindows -Wl,--no-insert-timestamp -o "$out/LovelyClipboard.exe" \
    "${objects[@]}" -lsynchronization -lws2_32 -ladvapi32 -lbcrypt -luserenv -lntdll \
    -lgdi32 -luser32 -lshell32 -ldwmapi "${link_args[@]}"
else
  cpu=x86_64
  if [[ "$1" == linux-arm64 ]]; then cpu=aarch64; fi
  "$clang" -target "$cpu-unknown-linux-gnu" -Wno-override-module -O2 -c -x ir ../ir/*.ll
  zig cc -target "$cpu-linux-gnu.2.34" -s "${objects[@]}" -ldl -lpthread -lm -o "$out/LovelyClipboard-$1"
fi
