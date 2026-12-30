#!/bin/zsh -f
# The fake gh below is a local release directory. This harness never contacts GitHub.
emulate -R zsh
setopt ERR_EXIT NO_UNSET PIPE_FAIL
umask 077
base=${0:a:h}
compiler="${LOVE_COMPILER:-lovec}"
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/fixture.XXXXXXXX")
sandbox=${sandbox:A}
trap 'rm -rf -- "$sandbox"' EXIT
cd "$sandbox"
mkdir -p bin releases tmp 'history one'
if [[ "${1:-}" == --native ]]; then
  mkdir src native
  cp -R "$base/../clip" "$base/../workspace.blood" src/
  cp "$base/Fixture.blood" src/clip/main.blood
  export BLOOD_CC="$base/../clang-sonoma" MACOSX_DEPLOYMENT_TARGET=14.0 BLOOD_JOBS=2
  export BLOOD_DB="$sandbox/db" BLOOD_CACHE_DIR="$sandbox/cache"
  (cd src; "$compiler" build clip.main --offline --release --opt 2 -o "$sandbox/probe")
fi
export HTTPS_PROXY=http://127.0.0.1:1 ALL_PROXY=http://127.0.0.1:1
export HOME="$sandbox" TMPDIR="$sandbox/tmp" LOVELY_HISTORY="$sandbox/history one"
export LOVELY_REPO="user/archive" LOVELY_KEY="$sandbox/test.key" LOCAL_RELEASES="$sandbox/releases"
unset GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN GITHUB_ENTERPRISE_TOKEN
cat > bin/gh <<'SHIM'
#!/bin/zsh -f
set -eu
root="$LOCAL_RELEASES"
if [[ "$1" == api ]]; then
  if [[ "$2" == user ]]; then print user; exit; fi
  if [[ "$2" == repos/user/archive ]]; then
    if [[ "${SIMULATE_PUBLIC:-}" == 1 ]]; then
      print '{"private":false,"visibility":"public","owner":{"login":"user","type":"User"},"full_name":"user/archive","fork":false,"archived":false}'
      exit
    fi
    print '{"private":true,"visibility":"private","owner":{"login":"user","type":"User"},"full_name":"user/archive","fork":false,"archived":false}'
    exit
  fi
  if [[ "$2" == --paginate ]]; then
    for folder in "$root"/*(N/); do
      [[ -f "$folder/published" ]] && print '[{"tag_name":"'"${folder:t}"'","draft":false}]'
    done
    exit 0
  fi
  exit 31
fi
[[ "$1" == release ]] || exit 32
dir="$root/$3"
case "$2" in
  create) mkdir "$dir" ;;
  upload) [[ "$4" == *.gpg ]] || exit 33; cp "$4" "$dir/" ;;
  edit) touch "$dir/published" ;;
  view) stat -f '%z' "$dir/index.gpg" ;;
  download) [[ -f "$dir/published" && "$4" == --pattern && "$6" == --output && "$7" == - ]] || exit 34
            print -r -- "$5" >> "$root/downloads"
            cat "$dir/$5" ;;
  *) exit 35 ;;
esac
SHIM
chmod +x bin/gh
export PATH="$sandbox/bin:$PATH"
[[ "$(command -v gh)" == "$sandbox/bin/gh" ]] || exit 36
# Exercise multiple packs, including a file which crosses a boundary.
sed 's/^targetMiB=64$/targetMiB=1/
s/pgrep -x LovelyClipboard/pgrep -x NoSuchQAProcessXYZ001/
s/gh api /fakeGitHub api /g
s/gh release /fakeGitHub release /g
/^emulate -R zsh$/a\
fakeGitHub() { /bin/zsh -f "$HOME/bin/gh" "$@"; }
' "$base/archive.command" > ./archive
if grep -E 'gh (api|release) ' ./archive; then exit 37; fi
chmod +x ./archive
if [[ "${1:-}" == --native ]]; then
  export LOVELY_HISTORY="$sandbox/native"
  ./probe seed "$LOVELY_HISTORY/History.sqlite3"
  ./archive init
  ./archive backup
  tag=$(./archive list)
  ./archive offload "$tag" 30 --remove-verified
  ./archive restore "$tag" 1
  ./archive restore "$tag" 2
  ./probe check "$LOVELY_HISTORY/History.sqlite3"
  print 'PASS native Love storage, archived and reloaded after garbage collection.'
  exit 0
fi
folder="A43FDAF0-4B6C-400C-8CBA-F4A29163E12A"
mkdir "$LOVELY_HISTORY/$folder"
: > "$LOVELY_HISTORY/$folder/2"
openssl rand -out "$LOVELY_HISTORY/$folder/0" 201
openssl rand -out "$LOVELY_HISTORY/$folder/1" 2345678
db="$LOVELY_HISTORY/History.sqlite3"
sqlite3 -init /dev/null "$db" <<'SQL'
PRAGMA auto_vacuum=INCREMENTAL;
CREATE TABLE clips(id INTEGER PRIMARY KEY AUTOINCREMENT,folder TEXT NOT NULL DEFAULT '',title TEXT NOT NULL,pin TEXT NOT NULL DEFAULT '',source TEXT NOT NULL,kind INTEGER,created INTEGER,seen INTEGER,hits INTEGER DEFAULT 1,alias TEXT NOT NULL DEFAULT '',bytes INTEGER,hash INTEGER);
CREATE TABLE bodies(id INTEGER PRIMARY KEY REFERENCES clips(id) ON DELETE CASCADE,data BLOB NOT NULL);
CREATE TABLE garbage(name TEXT PRIMARY KEY);
CREATE TRIGGER unlink_data AFTER DELETE ON clips WHEN old.folder!='' BEGIN INSERT OR IGNORE INTO garbage VALUES (old.folder); END;
CREATE TABLE tally(total INTEGER);
INSERT INTO tally VALUES(0);
CREATE TRIGGER plus AFTER INSERT ON clips BEGIN UPDATE tally SET total=total+new.bytes; END;
CREATE TRIGGER minus AFTER DELETE ON clips BEGIN UPDATE tally SET total=total-old.bytes; END;
INSERT INTO clips VALUES(1,'','Canary-81z · ציר','','org.synthetic',0,1,1,1,'',4,10),
(2,'','Pinned','b','org.synthetic',0,2,2,1,'Draft',2,11),
(3,'A43FDAF0-4B6C-400C-8CBA-F4A29163E12A','Image','','org.synthetic',1,3,3,1,'',2345879,12),
(4,'','Will change','','org.synthetic',0,4,4,1,'',4,13),
(5,'','The little test','','org.synthetic',0,5,5,1,'',2,14),
(6,'','Today','','org.synthetic',0,6,unixepoch()*1000000,1,'',2,15);
INSERT INTO bodies VALUES(1,x'000102FF'),(2,x'FF00'),(3,x'FEED'),(4,x'01020304'),(5,x'8899'),(6,x'7777');
SQL
./archive init
if SIMULATE_PUBLIC=1 ./archive backup >/dev/null 2>&1; then exit 45; fi
./archive backup
tag=$(./archive list)
[[ "$tag" == lc1-* ]]
./archive verify "$tag"
if grep -a -l -e 'Canary-81z' -e 'org.synthetic' "$LOCAL_RELEASES/$tag/"*.gpg; then exit 41; fi
./archive inspect "$tag" | jq -e '.items==6 and .images==1 and .pinned==1 and .packs==5 and .encrypted_catalog_bytes>0 and .temporary_catalog_bytes>0' >/dev/null
print 'Canary-81z' | ./archive search "$tag" --include-local | jq -se 'length==2 and .[0].snapshot=="local"' >/dev/null
rm -f releases/downloads
print 'CANARY-81z' | ./archive search > answer
jq -e '.id==1 and (.title|not)' answer >/dev/null
[[ "$(<releases/downloads)" == index.gpg ]]
print 'ציר' | ./archive search "$tag" --show | jq -e '.id==1 and (.title|contains("81z"))' >/dev/null
print "' OR 1=1 --" | ./archive search > answer
[[ ! -s answer ]]
LOVELY_KEY="$sandbox/bad.key" ./archive init
if LOVELY_KEY="$sandbox/bad.key" ./archive verify "$tag" >/dev/null 2>&1; then exit 42; fi
sqlite3 -init /dev/null "$db" "UPDATE clips SET hits=2 WHERE id=4; UPDATE bodies SET data=x'0099' WHERE id=5;"
./archive offload "$tag" 30
[[ "$(sqlite3 -init /dev/null "$db" 'SELECT count(*) FROM clips')" == 6 ]]
cp "releases/$tag/p1.gpg" tmp/save
printf 'broken' > "releases/$tag/p1.gpg"
if ./archive offload "$tag" 30 --remove-verified >/dev/null 2>&1; then exit 43; fi
[[ "$(sqlite3 -init /dev/null "$db" 'SELECT count(*) FROM clips')" == 6 ]]
cp tmp/save "releases/$tag/p1.gpg"
./archive offload "$tag" 30 --remove-verified
[[ "$(sqlite3 -init /dev/null "$db" 'SELECT group_concat(id) FROM clips ORDER BY id')" == 2,4,5,6 ]]
[[ "$(sqlite3 -init /dev/null "$db" 'SELECT count(*) FROM bodies')" == 4 ]]
./archive restore "$tag" 1
[[ "$(sqlite3 -init /dev/null "$db" 'SELECT hex(data) FROM bodies WHERE id=7')" == 000102FF ]]
./archive restore "$tag" 3
new=$(sqlite3 -init /dev/null "$db" 'SELECT folder FROM clips WHERE id=8')
[[ "$new" != "$folder" ]]
cmp "$LOVELY_HISTORY/$folder/0" "$LOVELY_HISTORY/$new/0"
cmp "$LOVELY_HISTORY/$folder/1" "$LOVELY_HISTORY/$new/1"
cmp "$LOVELY_HISTORY/$folder/2" "$LOVELY_HISTORY/$new/2"
[[ "$(sqlite3 -init /dev/null "$db" 'SELECT total FROM tally')" == 2345893 ]]
[[ -z "$(find tmp -name 'lc.*' -print)" ]] || exit 44
print 'PASS local release simulation, encrypted search, tamper protection, selective offload and small and split-file restores.'
