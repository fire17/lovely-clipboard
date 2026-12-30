#!/bin/zsh
set -eu
cd "${0:h}/.."
src="$PWD"
compiler="${LOVE_COMPILER:-lovec}"
qa=$(mktemp -d "${TMPDIR:-/tmp}/LovelyClipboard-transfer.XXXXXX")
trap 'rm -rf -- "$qa"' EXIT
mkdir "$qa/src"
cp -R clip workspace.blood "$qa/src/"
cp Tests/Transfer.blood "$qa/src/clip/main.blood"
export BLOOD_CC="$src/clang-sonoma" MACOSX_DEPLOYMENT_TARGET=14.0 BLOOD_JOBS=4
export BLOOD_DB="$qa/db" BLOOD_CACHE_DIR="$qa/cache"
cd "$qa/src"
"$compiler" build clip.main --offline --release --opt 2 -o "$qa/probe"
cd "$qa"
for pass in 1 2 3 4 5; do
    name="LovelyClipboard-QA-$(uuidgen)"
    mkdir "$qa/$pass"
    : >sender.log
    ./probe send "$name" "$qa/$pass" 2>sender.log &
    pid=$!
    for i in {1..150}; do
        grep -q '^READY ' sender.log && break
        sleep 0.1
    done
    crc=$(awk '/^READY / {print $2}' sender.log)
    if [[ -z "$crc" ]]; then cat sender.log; exit 1; fi
    ./probe receive "$name" "$crc"
    wait "$pid"
    cat sender.log
    rm -rf -- "$qa/$pass"
done
