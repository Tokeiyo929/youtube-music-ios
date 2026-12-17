#!/usr/bin/env bash
# Verifies the favorite (fav/resource/deal) chain against the real API with
# the user's own credentials — everything the -404「你访问的内容不存在」
# diagnosis needs that does not need a device:
#
#   1. nav with SESSDATA resolves mid (also proves the credential is alive)
#   2. created/list-all lists real self-built folders (the only trustworthy
#      default-fav source; the mid fallback was removed — see defaultFavFolderFid)
#   3. aid math: BiliIDConverter's pure math vs the view API's own aid for
#      the same bvid (rid validity)
#
# Stage 4 (--write) fires a real deal add+del round-trip on a target video:
#   bash tests/verify_fav.sh --write [bvid] [SESSDATA] [jct]
# Without --write it is strictly read-only: any request below never mutates
# the account.
#
# SESSDATA/jct can come from args or the environment (BILI_SESSDATA/BILI_JCT).
# Run from anywhere: bash tests/verify_fav.sh [--write] [bvid] [SESSDATA] [jct]
set -uo pipefail

WRITE=0
if [ "${1:-}" = "--write" ]; then WRITE=1; shift; fi
BV="${1:-BV1GJ411x7h7}"
SESSDATA="${2:-${BILI_SESSDATA:-}}"
JCT="${3:-${BILI_JCT:-}}"

UA_API="youtube-music-ios/1.0"
REF="https://www.bilibili.com/"

fail() { echo "FAIL: $1"; exit 1; }
fetch() { curl -sS -A "$UA_API" -H "Referer: $REF" "$1"; }

[ -n "$SESSDATA" ] || fail "SESSDATA missing (args 2 or env BILI_SESSDATA)"
[ -n "$JCT" ] || fail "bili_jct missing (args 3 or env BILI_JCT)"
COOKIE="buvid3=$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n'); buvid4=$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')-infoc; SESSDATA=$SESSDATA; bili_jct=$JCT"

# 1. nav: credential alive + mid
nav=$(fetch -b "$COOKIE" "https://api.bilibili.com/x/web-interface/nav")
code=$(echo "$nav" | python -c "import sys,json;d=json.load(sys.stdin);print(d.get('code'))" 2>/dev/null) || fail "nav transport"
[ "$code" = "0" ] || fail "nav code=$code (SESSDATA dead or gated)"
mid=$(echo "$nav" | python -c "import sys,json;print(json.load(sys.stdin)['data']['mid'])") || fail "nav mid parse"
echo "PASS nav: mid=$mid"

# 2. created/list-all: real self-built folders
folders=$(fetch -b "$COOKIE" "https://api.bilibili.com/x/v3/fav/folder/created/list-all?up_mid=$mid")
echo "$folders" | python -c "import sys,json;d=json.load(sys.stdin);fs=d.get('data') or [];print('PASS list-all: code=%s, %d folder(s)'%(d.get('code'),len(fs)));[print('  fid=%s  %s  (medias=%s)'%(f.get('id'),f.get('title'),f.get('media_count'))) for f in fs[:5]]" || { echo "FAIL: list-all undecodable: $(echo "$folders" | head -c 300)"; exit 1; }
fid=$(echo "$folders" | python -c "import sys,json;fs=json.load(sys.stdin).get('data') or [];print(fs[0]['id'] if fs else '')")
[ -n "$fid" ] || { echo "FAIL: list-all empty — no real folder fid (app would reject honestly instead of firing deal)"; exit 1; }

# 3. aid math vs view API
aid_math=$(python - "$BV" <<'PYEOF'
import sys
bvid = sys.argv[1]
xor = 23442827791579
mask = 2251799813685247
table = "Fc0i2" + "9Re7" + "bPdx" + "STqL" + "3mAK" + "hDwv" + "nBWJ" + "U8Yo" + "tGIr" + "u56s" + "zM1l" + "QXN4" + "caOp" + "gfHV" + "jEey" + "k"
b = list(bvid)
b[3], b[9] = b[9], b[3]
b[4], b[7] = b[7], b[4]
b = b[3:]
tmp = 0
for ch in b:
    idx = table.find(ch)
    if idx < 0:
        print("BADCHAR"); sys.exit(1)
    tmp = tmp * 58 + idx
print((tmp & mask) ^ xor)
PYEOF
) || fail "aid math port"
aid_view=$(fetch "https://api.bilibili.com/x/web-interface/view?bvid=$BV" | python -c "import sys,json;print(json.load(sys.stdin)['data']['aid'])" 2>/dev/null) || fail "view aid parse"
echo "aid math=$aid_math view=$aid_view"
[ "$aid_math" = "$aid_view" ] || fail "aid math mismatch for $BV — rid validity broken at conversion"
echo "PASS aid math == view aid"
# mid-vs-fid sanity (the removed fallback's guess, informational)
if [ "$mid" = "$fid" ]; then echo "NOTE: fid==mid (old-style account; fallback would have worked here)"; else echo "NOTE: fid=$fid != mid=$mid (mid fallback would have produced a -404 on this account)"; fi

# 4. deal round-trip (--write only): real add then del, state restored
if [ "$WRITE" = "1" ]; then
  post() { curl -sS -A "$UA_API" -H "Referer: $REF" -H "Origin: https://www.bilibili.com" -b "$COOKIE" --data "rid=$1&type=2&add_media_ids=$2&del_media_ids=$3&csrf=$JCT" "https://api.bilibili.com/x/v3/fav/resource/deal"; }
  r=$(post "$aid_math" "$fid" "")
  echo "deal add: $(echo "$r" | head -c 200)"
  code=$(echo "$r" | python -c "import sys,json;print(json.load(sys.stdin).get('code'))" 2>/dev/null) || fail "deal add transport"
  [ "$code" = "0" ] || fail "deal add code=$code"
  r=$(post "$aid_math" "" "$fid")
  echo "deal del: $(echo "$r" | head -c 200)"
  code=$(echo "$r" | python -c "import sys,json;print(json.load(sys.stdin).get('code'))" 2>/dev/null) || fail "deal del transport"
  [ "$code" = "0" ] || fail "deal del code=$code"
  echo "PASS deal round-trip (favorite added then removed)"
else
  echo "SKIP deal round-trip (read-only run; rerun with --write to fire a real add+del)"
fi
echo "ALL PASS"
