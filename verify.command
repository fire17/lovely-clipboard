#!/bin/zsh -f
# Validate the three original 1.1 binaries. A rebuild has different hashes.
set -eu
dir="${0:A:h}/Signatures"
release="${1:-${0:A:h}/..}"
sigs="${2:-$dir}"
sigs=${sigs:A}
cd "$release"
for binary in LovelyClipboard.exe LovelyClipboard-linux-x64; do
  if [[ ! -f "$sigs/$binary.sig" ]]; then
    print -u2 "Missing $binary.sig. Pass the release directory and detached signature directory."
    exit 1
  fi
done
shasum -a 256 -c "$dir/SHA256SUMS"
# The pinned macOS executable includes its Developer ID signature.
codesign --verify --deep --strict -R='anchor apple generic' LovelyClipboard.app
team=$(codesign -dv LovelyClipboard.app 2>&1 | sed -n 's/^TeamIdentifier=//p')
[[ "$team" =~ '^[A-Z0-9]{10}$' ]] || { print -u2 "Missing signing team."; exit 1; }
signer="anchor apple generic and certificate leaf[subject.OU] = \"$team\""
for binary in LovelyClipboard.exe LovelyClipboard-linux-x64; do
  codesign --verify --strict --verbose=2 -R="$signer" --detached "$sigs/$binary.sig" "$binary"
done
print 'All three executables match the release and share a signing team.'
