#!/bin/zsh -f
set -eu
umask 077
src=${0:A:h:h}
compiler="${LOVE_COMPILER:-lovec}"
qa=$(mktemp -d "${TMPDIR:-/tmp}/LovelyClipboard-import.XXXXXXXX")
qa=${qa:A}
trap 'rm -rf -- "$qa"' EXIT
cd "$qa"
mkdir src
cp -R "$src/clip" "$src/workspace.blood" src/
cp "$src/Tests/Migration.blood" src/clip/main.blood
export BLOOD_CC="$src/clang-sonoma" MACOSX_DEPLOYMENT_TARGET=14.0 BLOOD_JOBS=2
export BLOOD_DB="$qa/db" BLOOD_CACHE_DIR="$qa/cache"
(cd src; "$compiler" build clip.main --offline --release --opt 2 -o "$qa/probe")
sqlite3 -init /dev/null -bail Storage.sqlite <<'SQL'
CREATE TABLE ZHISTORYITEM(Z_PK INTEGER PRIMARY KEY,ZTITLE,ZAPPLICATION,ZPIN,ZFIRSTCOPIEDAT,ZLASTCOPIEDAT,ZNUMBEROFCOPIES);
CREATE TABLE ZHISTORYITEMCONTENT(Z_PK INTEGER PRIMARY KEY,ZTYPE,ZVALUE,ZITEM);
INSERT INTO ZHISTORYITEM VALUES
(21,'Note · 雪','org.synthetic','b',1,3,7),
(22,'Image',NULL,NULL,2,6,1),
(23,'Title only',NULL,NULL,3,5,NULL);
INSERT INTO ZHISTORYITEMCONTENT VALUES
(1,'public.utf8-plain-text',CAST('Test · 雪' AS BLOB),21),
(2,'public.rtf',CAST('Format' AS BLOB),21),
(3,'public.png',zeroblob(300001),22),
(4,'public.utf8-plain-text',CAST('orphan' AS BLOB),999);
SQL
chmod 400 Storage.sqlite
shasum -a 256 Storage.sqlite > before
./probe "$qa"
shasum -a 256 -c before
print 'PASS read-only Maccy import, interrupted writes, resume, representations, pins and deletion'
