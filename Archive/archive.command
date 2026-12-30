#!/bin/zsh -f
# External, opt-in backup utility for LovelyClipboard on macOS.
# Only encrypted release assets pass through gh. No Git working copy.
emulate -R zsh
setopt ERR_EXIT NO_UNSET PIPE_FAIL
umask 077
export LC_ALL=C GH_HOST=github.com GH_PROMPT_DISABLED=1 GH_NO_UPDATE_NOTIFIER=1
unset GH_DEBUG
fail() { print -ru2 -- "$*"; exit 1; }
usage() {
  cat <<'USAGE'
Set LOVELY_KEY to a separate absolute file path. Set LOVELY_REPO to
your existing private GitHub repository in OWNER/NAME format.
  archive.command init                       Create a private random key
  archive.command backup                     Publish one encrypted snapshot
  archive.command list                       List published snapshots
  archive.command inspect TAG                Show counts and catalog footprint
  archive.command search [TAG] [--show] [--include-local]
                                             Read query from stdin
  archive.command verify TAG                 Verify every remote pack
  archive.command restore TAG ID             Add a clip back to local history
  archive.command offload TAG DAYS           Count unchanged old unpinned clips
  archive.command offload TAG DAYS --remove-verified
                                             Verify, then remove those clips
Quit LovelyClipboard before backup, restore or offload. Read README.md first.
USAGE
}
op=${1:-help}
if [[ "$op" == help || "$op" == --help ]]; then usage; exit 0; fi
shift
repo=${LOVELY_REPO:-}
keyfile=${LOVELY_KEY:-}
historyRoot=${LOVELY_HISTORY:-"$HOME/Library/Application Support/LovelyClipboard"}
historyRoot=${historyRoot:A}
db="$historyRoot/History.sqlite3"
validTag() { [[ "$1" =~ '^lc1-[0-9]{8}T[0-9]{6}Z-[a-f0-9]{16}$' ]]; }
uint() { [[ "$1" =~ '^(0|[1-9][0-9]{0,17})$' ]]; }
folderID() { [[ "$1" =~ '^[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}$' ]]; }
nbytes() { stat -f '%z' "$1"; }
sha() { openssl dgst -sha256 < "$1" | awk '{print $NF}'; }
sql() { sqlite3 -init /dev/null -batch -bail -cmd 'PRAGMA trusted_schema=OFF;' -cmd '.timeout 3000' "$@"; }
quote() { print -rn -- "$1" | sed "s/'/''/g"; }
offline() {
  if pgrep -x LovelyClipboard >/dev/null; then fail "Quit LovelyClipboard before changing or archiving its files."; fi
  [[ -d "$historyRoot" && -f "$db" && ! -L "$db" ]] || fail "Initialize LovelyClipboard on this Mac first."
}
if [[ "$op" != list ]]; then
  [[ "$keyfile" == /* && ! -L "$keyfile" && "${keyfile:A}" != "$historyRoot/"* ]] || fail "Use an absolute LOVELY_KEY file outside the history directory."
  if [[ "$op" == init ]]; then
    [[ $# == 0 && ! -e "$keyfile" && -d "${keyfile:h}" ]] || fail "Choose a new key path in an existing private directory."
    setopt NO_CLOBBER
    openssl rand -hex 32 > "$keyfile"
    print 'Key created. Save a second offline copy before offloading anything.'
    exit 0
  fi
  [[ -f "$keyfile" && -O "$keyfile" && "$(stat -f '%Lp' "$keyfile")" == 600 && "$(nbytes "$keyfile")" == 65 ]] &&
    grep -Eq '^[a-f0-9]{64}$' "$keyfile" || fail "Need the original 0600 archive key. Keep it outside the repository."
fi
[[ "$repo" =~ '^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$' ]] || fail "Set LOVELY_REPO to OWNER/NAME."
owner=$(gh api user --jq '.login')
checkPrivate() {
  gh api "repos/$repo" | jq -e --arg owner "$owner" --arg repo "$repo" '
    (.full_name|ascii_downcase)==($repo|ascii_downcase) and .private==true and
    .visibility=="private" and .owner.type=="User" and .owner.login==$owner and
    .fork==false and .archived==false' >/dev/null || fail 'Require a personal private repository owned by the signed-in account.'
}
checkPrivate
release() { gh release "$@" --repo "github.com/$repo"; }
snapshots() {
  gh api --paginate "repos/$repo/releases?per_page=100" |
    jq -r '.[]|select(.draft==false)|.tag_name|select(test("^lc1-[0-9]{8}T[0-9]{6}Z-[a-f0-9]{16}$"))'
}
if [[ "$op" == list ]]; then snapshots; exit 0; fi
for tool in sqlite3 openssl gpg jq; do
  command -v "$tool" >/dev/null || fail "Need $tool."
done
tmp=$(mktemp -d "${TMPDIR:-/tmp}/lc.XXXXXXXX")
tmp=${tmp:A}
[[ "$tmp" != *"'"* ]] || fail 'Choose a TMPDIR without single quotes.'
index="$tmp/catalog"
cleanup() {
  rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 130' HUP INT TERM
# zsh ERR_EXIT can skip EXIT traps from inside functions. Keep a waiting
# parent responsible for deleting all decrypted files, even on GPG failure.
unsetopt ERR_EXIT
(
setopt ERR_EXIT NO_UNSET PIPE_FAIL
mkdir "$tmp/gpg"
export SQLITE_TMPDIR="$tmp"
cd "$tmp"
if [[ "$op" == backup || "$op" == restore || "$op" == offload ]]; then
  offline
  zmodload zsh/system
  [[ ! -L "$historyRoot/.archive-lock" ]] || fail 'Invalid lock file.'
  : >> "$historyRoot/.archive-lock"
  zsystem flock -t 0 -f lockFD "$historyRoot/.archive-lock" || fail "Another archive operation is using this history."
fi
catalog() { sql "$index" "$@"; }
crypto() {
  gpg --no-options --homedir "$tmp/gpg" --quiet --batch --no-tty \
      --no-autostart --no-auto-key-retrieve --pinentry-mode loopback --passphrase-fd 3 \
      --no-symkey-cache "$@" 3< "$keyfile"
}
# Check for an integrity-protected symmetric message before opening any plaintext.
fetch() {
  local volume=$1 asset=$2 dest=$3
  rm -f -- "$dest"
  release download "$volume" --pattern "$asset" --output - |
    crypto --status-fd 4 --output "$dest" --decrypt 4> "$tmp/result"
  grep -Fqx '[GNUPG:] DECRYPTION_INFO 2 9 0' "$tmp/result" &&
    grep -Fqx '[GNUPG:] DECRYPTION_OKAY' "$tmp/result" &&
    grep -Fqx '[GNUPG:] GOODMDC' "$tmp/result" || fail "Unauthenticated archive."
}
sendFile() {
  local volume=$1 asset=$2 file=$3 compress=$4
  crypto --symmetric --s2k-count 65011712 --cipher-algo AES256 --force-mdc --compress-algo "$compress" \
    --output "$tmp/$asset" < "$file"
  checkPrivate
  release upload "$volume" "$tmp/$asset"
  rm -- "$tmp/$asset"
}
openIndex() {
  validTag "$tag" || fail 'Invalid snapshot ID.'
  fetch "$tag" index.gpg "$index"
  [[ "$(catalog "SELECT snapshot FROM format WHERE version=1")" == "$tag" ]] || fail "Mismatched snapshot."
  [[ "$(catalog 'PRAGMA quick_check')" == ok ]] || fail 'Damaged catalog.'
  [[ "$(catalog "SELECT count(*) FROM items i WHERE NOT EXISTS (SELECT 1 FROM packs WHERE slot=i.slot)
    OR (i.folder<>'' AND i.bytes IS NOT (SELECT sum(bytes) FROM files f WHERE i.id=f.id));")" == 0 ]] ||
    fail 'Missing body or file references.'
  [[ "$(catalog "SELECT count(*) FROM spans s LEFT JOIN packs p USING(slot)
     WHERE p.slot IS NULL OR s.off<0 OR s.len<=0 OR s.off+s.len>p.size;")" == 0 ]] ||
    fail 'Invalid file ranges.'
  [[ "$(catalog 'SELECT count(*) FROM files f WHERE f.bytes IS NOT
    coalesce((SELECT sum(len) FROM spans s WHERE s.id=f.id AND s.ord=f.ord),0);')" == 0 ]] || fail 'Missing file ranges.'
}
# A release holds up to 900 payload assets. Extra volumes use sibling tags.
volumeOf() {
  local v=$(( ($1-1) / 900 ))
  if (( v==0 )); then print -r -- "$tag"; else print -r -- "$tag-v$v"; fi
}
newDraft() {
  checkPrivate
  release create "$1" --draft --latest=false --title "$1" --notes 'Encrypted LovelyClipboard archive' >/dev/null
}
publish() { checkPrivate; release edit "$1" --draft=false --latest=false >/dev/null; }
packNo=0
pushPack() {
  local file=$1 vol digest size
  packNo=$((packNo+1))
  vol=$(volumeOf "$packNo")
  if (( packNo>1 && (packNo-1)%900==0 )); then
    if (( packNo>901 )); then publish "$(volumeOf $((packNo-1)))"; fi
    newDraft "$vol"
  fi
  digest=$(sha "$file")
  size=$(nbytes "$file")
  [[ "$digest" =~ '^[0-9a-f]{64}$' ]] || fail 'Hash failure.'
  catalog "INSERT INTO packs VALUES($packNo,$size,'$digest');"
  sendFile "$vol" "p$packNo.gpg" "$file" none
  rm -- "$file"
}
loaded=0
pullPack() {
  local n=$1 expected actual
  uint "$n" && (( n>0 )) || fail "Invalid pack."
  if [[ "$loaded" == "$n" ]]; then return 0; fi
  expected=$(catalog "SELECT digest FROM packs WHERE slot=$n")
  [[ "$expected" =~ '^[0-9a-f]{64}$' ]] || fail "Unknown pack."
  fetch "$(volumeOf "$n")" "p$n.gpg" "$tmp/part"
  actual=$(sha "$tmp/part")
  [[ "$expected" == "$actual" ]] || fail "Pack $n does not match the catalog."
  loaded=$n
}
verifyAll() {
  catalog 'SELECT slot FROM packs ORDER BY slot' > slots
  [[ -s slots ]] || fail "Empty snapshot."
  local slot expected actual
  while read -r slot; do
    pullPack "$slot"
    expected=$(catalog "SELECT count(*) FROM items WHERE slot=$slot")
    if (( expected>0 )); then
      actual=$(sql "$tmp/part" "ATTACH '$index' AS a; SELECT count(*) FROM a.items i JOIN main.bodies b USING(id)
        WHERE i.slot=$slot AND sha3(b.data,256)=i.bodyDigest;")
      [[ "$expected" == "$actual" ]] || fail 'Archived body verification failed.'
    fi
  done < slots
  print "Verified $(catalog 'SELECT count(*) FROM items') clips and $loaded packs in $tag."
}

# The catalog holds searchable metadata, digests and byte ranges. Body packs
# are SQLite files assembled from immutable item IDs. Large data is streamed
# into fixed-size raw packs with per-file offsets for selective restores.
targetMiB=64
backup() {
  offline
  tag="lc1-$(date -u '+%Y%m%dT%H%M%SZ')-$(openssl rand -hex 8)"
  local source; source=$(quote "$db")
  local limit=$((targetMiB*1048576))
  catalog "ATTACH '$source' AS src;
    BEGIN;
    CREATE TABLE format(version INTEGER,snapshot TEXT);
    INSERT INTO format VALUES(1,'$tag');
    CREATE TABLE packs(slot INTEGER PRIMARY KEY,size INTEGER,digest TEXT);
    CREATE TABLE files(id INTEGER,ord INTEGER,bytes INTEGER,digest TEXT,PRIMARY KEY(id,ord)) WITHOUT ROWID;
    CREATE TABLE spans(id INTEGER,ord INTEGER,seq INTEGER,slot INTEGER,off INTEGER,len INTEGER,PRIMARY KEY(id,ord,seq)) WITHOUT ROWID;
    CREATE TABLE items AS WITH records AS (
      SELECT c.id,c.folder,c.title,c.pin,c.source,c.kind,c.created,c.seen,c.hits,c.alias,c.bytes,c.hash,
             sha3(b.data,256) AS bodyDigest,
             (sum(length(b.data)) OVER (ORDER BY c.id)-length(b.data))/$limit AS bucket
        FROM src.clips c JOIN src.bodies b ON c.id=b.id
    ) SELECT *,dense_rank() OVER (ORDER BY bucket) AS slot FROM records;
    CREATE UNIQUE INDEX ids ON items(id);
    COMMIT;"
  local n; n=$(catalog 'SELECT count(*) FROM items')
  [[ "$n" == "$(sql "$db" 'SELECT count(*) FROM clips')" ]] || fail 'Missing bodies or history changed.'
  (( n>0 )) || fail "No clips to back up."
  print "Publishing $n clips under $tag to $repo."
  newDraft "$tag"
  local slot
  catalog 'SELECT DISTINCT slot FROM items ORDER BY slot' > groups
  while read -r slot; do
    sql payload "ATTACH '$source' AS src;ATTACH '$index' AS a;
      CREATE TABLE bodies(id INTEGER PRIMARY KEY,data BLOB);
      INSERT INTO bodies SELECT b.id,b.data FROM a.items i JOIN src.bodies b USING (id)
        WHERE i.slot=$slot AND i.bodyDigest=sha3(b.data,256);"
    [[ "$(sql payload 'SELECT count(*) FROM bodies')" == "$(catalog "SELECT count(*) FROM items WHERE slot=$slot")" ]] ||
      fail "Local history changed during backup."
    pushPack payload
    [[ "$slot" == "$packNo" ]] || fail 'Group mismatch.'
  done < groups
  catalog "SELECT id,folder,bytes FROM items WHERE folder<>'' ORDER BY id" > folders
  local id folder bytes dir ord file length digest total used=0 left doneMiB actual seq
  : > ranges.sql
  while IFS='|' read -r id folder bytes; do
    uint "$id" && folderID "$folder" || fail "Unexpected storage folder."
    dir="$historyRoot/$folder"
    [[ -d "$dir" && ! -L "$dir" ]] || fail "Missing folder for $id."
    total=0
    ord=0
    for file in "$dir"/*(Nn); do
      [[ "${file:t}" == "$ord" && -f "$file" && ! -L "$file" ]] || fail "Invalid storage layout for $id."
      length=$(nbytes "$file")
      digest=$(sha "$file")
      [[ "$digest" =~ '^[0-9a-f]{64}$' ]] || fail "Bad file for $id."
      print "INSERT INTO files VALUES($id,$ord,$length,'$digest');" >> ranges.sql
      doneMiB=0
      seq=0
      while (( doneMiB*1048576 < length )); do
        left=$(( (limit-used)/1048576 ))
        if (( left==0 )); then
          pushPack bulk
          used=0
          left=$targetMiB
        fi
        dd if="$file" bs=1m skip="$doneMiB" count="$left" >>bulk 2>dd.log || fail "Error reading $id."
        actual=$(( $(nbytes bulk)-used ))
        (( actual>0 && actual<=left*1048576 )) || fail "File changed during transfer."
        print "INSERT INTO spans VALUES($id,$ord,$seq,$((packNo+1)),$used,$actual);" >> ranges.sql
        used=$((used+actual))
        doneMiB=$((doneMiB+left))
        total=$((total+actual))
        seq=$((seq+1))
      done
      ord=$((ord+1))
    done
    (( ord>0 && total==bytes )) || fail "Incomplete data for $id."
  done < folders
  if (( used>0 )); then pushPack bulk; fi
  if (( packNo>900 )); then publish "$(volumeOf "$packNo")"; fi
  { print 'BEGIN;'; cat ranges.sql; print 'COMMIT;'; } | catalog
  offline
  sendFile "$tag" index.gpg "$index" zlib
  local expected; expected=$(sha "$index")
  publish "$tag"
  openIndex
  [[ "$expected" == "$(sha "$index")" ]] || fail 'Uploaded index did not round-trip.'
  print "Published $tag. $(nbytes "$index") index bytes before encryption. Local history unchanged."
  print "Verify on demand with archive.command verify $tag"
}
searchIndex() {
  local show=0 include=0 tagFilter='' query expr output
  for arg in "$@"; do
    if [[ "$arg" == --show ]]; then show=1
    elif [[ "$arg" == --include-local ]]; then include=1
    else validTag "$arg" && [[ -z "$tagFilter" ]] || fail "Expected a snapshot ID."; tagFilter=$arg
    fi
  done
  if [[ -t 0 ]]; then print -rn -u2 -- 'Search titles, aliases or source apps > '; fi
  IFS= read -r query || [[ -n "$query" ]] || fail 'Expected a query line.'
  [[ -n "$query" ]] || fail 'Enter a nonempty query.'
  # Feed the search expression through stdin so query text does not become
  # part of the SQLite or GitHub command line. Encode arbitrary quotes safely.
  expr=$(print -rn -- "$query" | od -An -tx1 -v | tr -d ' \n')
  output="'$repo' AS repository,id,kind,bytes,seen,hits"
  if (( show )); then output="$output,title,alias,source"; fi
  if (( include )); then
    [[ -f "$db" && ! -L "$db" ]] || fail 'Local history is unavailable.'
    print -r -- "WITH q(v) AS (SELECT lower(CAST(X'$expr' AS TEXT)))
      SELECT 'local' AS snapshot,id,kind,bytes,seen,hits$(if (( show )); then print ',title,alias,source'; fi)
      FROM clips,q WHERE instr(lower(title),v)>0 OR instr(lower(alias),v)>0 OR instr(lower(source),v)>0
      ORDER BY seen DESC;" | sql -readonly -json "$db" | jq -c '.[]'
  fi
  if [[ -n "$tagFilter" ]]; then print -r -- "$tagFilter" > tags; else snapshots > tags; fi
  while read -r tag; do
    openIndex
    print -r -- "WITH q(v) AS (SELECT lower(CAST(X'$expr' AS TEXT)))
      SELECT '$tag' AS snapshot,$output FROM items,q WHERE instr(lower(title),v)>0 OR
      instr(lower(alias),v)>0 OR instr(lower(source),v)>0 ORDER BY seen DESC;" |
      sql -json "$index" | jq -c '.[]'
  done < tags
}
restore() {
  local id=$1 slot old fresh='' dest src="$tmp/part" file ord seq off len n digest expected actual
  offline
  uint "$id" || fail 'Expected a numeric clip ID.'
  openIndex
  slot=$(catalog "SELECT slot FROM items WHERE id=$id")
  uint "$slot" || fail "No such clip."
  old=$(catalog "SELECT folder FROM items WHERE id=$id")
  if [[ -n "$old" ]]; then
    folderID "$old" || fail 'Invalid folder.'
    fresh=$(uuidgen)
    dest="$tmp/restored"
    mkdir "$dest"
    catalog "SELECT ord,seq,slot,off,len FROM spans WHERE id=$id ORDER BY ord,seq" > segments
    [[ -s segments ]] || fail "Missing external contents."
    while IFS='|' read -r ord seq n off len; do
      uint "$ord" && uint "$off" && uint "$len" || fail 'Invalid segment.'
      pullPack "$n"
      # head can close its pipe before tail exits. The file checks below
      # verify both the complete byte count and every reconstructed file.
      (unsetopt PIPE_FAIL; tail -c "+$((off+1))" "$src" | head -c "$len") >> "$dest/$ord"
    done < segments
    catalog "SELECT ord,bytes,digest FROM files WHERE id=$id ORDER BY ord" > checks
    actual=0
    while IFS='|' read -r ord len digest; do
      uint "$ord" || fail 'Invalid ordinal.'
      file="$dest/$ord"
      if [[ "$len" == 0 && ! -e "$file" ]]; then : > "$file"; fi
      [[ -f "$file" && "$(nbytes "$file")" == "$len" && "$(sha "$file")" == "$digest" ]] || fail 'Incomplete restore.'
      actual=$((actual+len))
    done < checks
    expected=$(catalog "SELECT bytes FROM items WHERE id=$id")
    [[ "$actual" == "$expected" ]] || fail 'External data size mismatch.'
  fi
  pullPack "$slot"
  [[ "$(sql "$src" "SELECT hex(sha3(data,256)) FROM bodies WHERE id=$id")" == "$(catalog "SELECT hex(bodyDigest) FROM items WHERE id=$id")" ]] ||
    fail 'Clip body integrity check failed.'
  offline
  if [[ -n "$fresh" ]]; then
    [[ ! -e "$historyRoot/$fresh" ]] || fail 'Folder already exists.'
    # A fresh folder avoids collisions with a pending deletion in garbage.
    sql "$db" "INSERT INTO garbage VALUES('$fresh');"
    mv "$dest" "$historyRoot/$fresh"
  fi
  sql "$db" "PRAGMA foreign_keys=ON;
    ATTACH '$index' AS a;ATTACH '$src' AS p;BEGIN IMMEDIATE;
    INSERT INTO clips(folder,title,pin,source,kind,created,seen,hits,alias,bytes,hash)
      SELECT '$fresh',title,CASE WHEN pin IN (SELECT pin FROM main.clips) THEN '' ELSE pin END,
        source,kind,created,unixepoch()*1000000,hits,alias,bytes,hash
      FROM a.items WHERE id=$id;
    INSERT INTO main.bodies SELECT last_insert_rowid(),data FROM p.bodies WHERE id=$id;
    DELETE FROM garbage WHERE name='$fresh';
    COMMIT;SELECT 'Restored as local ID '||last_insert_rowid();"
}

offload() {
  local days=$1 commit=$2 cutoff equal query counts file ord hash folder
  offline
  uint "$days" && (( days<=106751991 )) || fail 'Expected a nonnegative age in days.'
  [[ -z "$commit" || "$commit" == --remove-verified ]] || fail 'Unexpected offload flag.'
  openIndex
  cutoff=$(( ($(date +%s)-days*86400)*1000000 ))
  # Re-run this predicate inside the final write transaction. New, renamed,
  # edited, repinned or reused entries must stay local.
  equal="c.id=i.id AND c.pin='' AND i.pin='' AND c.seen<$cutoff AND
    (c.folder,c.title,c.source,c.kind,c.created,c.seen,c.hits,c.alias,c.bytes,c.hash) IS
    (i.folder,i.title,i.source,i.kind,i.created,i.seen,i.hits,i.alias,i.bytes,i.hash)
    AND sha3(b.data,256)=i.bodyDigest"
  query="FROM main.clips c JOIN main.bodies b ON b.id=c.id JOIN a.items i ON $equal"
  counts=$(sql "$db" "ATTACH '$index' AS a; SELECT count(*),coalesce(sum(c.bytes),0) $query;")
  print "Eligible unpinned clips    ${counts%%|*}    Payload bytes    ${counts##*|}"
  if [[ -z "$commit" || "$counts" == '0|'* ]]; then print "Dry run or no eligible clips. No change."; return; fi
  verifyAll
  sql "$db" "ATTACH '$index' AS a;
    SELECT i.folder,f.ord,f.digest $query JOIN a.files f ON f.id=c.id ORDER BY i.id,f.ord;" > localfiles
  while IFS='|' read -r folder ord hash; do
    folderID "$folder" && uint "$ord" || fail 'Invalid external reference.'
    file="$historyRoot/$folder/$ord"
    [[ -f "$file" && ! -L "$file" && ! -L "${file:h}" && "$(sha "$file")" == "$hash" ]] ||
      fail "An external file changed. Local copies retained."
  done < localfiles
  checkPrivate
  offline
  sql "$db" "PRAGMA foreign_keys=ON;PRAGMA secure_delete=ON;ATTACH '$index' AS a;
    BEGIN IMMEDIATE;
    DELETE FROM main.clips WHERE id IN (SELECT c.id $query);
    COMMIT;
    SELECT 'Offloaded '||changes()||' unchanged entries.';
    PRAGMA main.wal_checkpoint(TRUNCATE);PRAGMA main.incremental_vacuum;" | sed -n '/^Offloaded /p'
  print 'Restart LovelyClipboard to reclaim any pending external files.'
}
case "$op" in
  backup) [[ $# == 0 ]] || fail 'Unexpected backup argument.'; backup ;;
  search) searchIndex "$@" ;;
  inspect)
    [[ $# == 1 ]] || fail 'Expected TAG.'
    tag=$1
    openIndex
    encryptedBytes=$(release view "$tag" --json assets --jq '.assets[] | select(.name=="index.gpg") | .size')
    uint "$encryptedBytes" || fail 'Missing index size.'
    sql -json "$index" "SELECT '$tag' AS snapshot,count(*) AS items,
      sum(kind=0) AS text,sum(kind=1) AS images,sum(kind=2) AS file_groups,sum(pin<>'') AS pinned,
      sum(bytes) AS content_bytes,$(nbytes "$index") AS temporary_catalog_bytes,$encryptedBytes AS encrypted_catalog_bytes,
      (SELECT sum(size) FROM packs) AS pack_bytes,(SELECT count(*) FROM packs) AS packs
      FROM items;" | jq '.[0]'
    ;;
  verify) [[ $# == 1 ]] || fail 'Expected TAG.'; tag=$1; openIndex; verifyAll ;;
  restore) [[ $# == 2 ]] || fail 'Expected TAG ID.'; tag=$1; restore "$2" ;;
  offload) [[ $# == 2 || $# == 3 ]] || fail 'Expected TAG DAYS [--remove-verified].'; tag=$1; offload "$2" "${3:-}" ;;
  *) usage; exit 1 ;;
esac

)
rc=$?
exit "$rc"
