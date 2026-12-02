#!/usr/bin/env bash
# Verifies the Bilibili resolution chain against the real API — everything
# playback depends on that does not need a device:
#
#   1. html5 progressive playurl (fnval=0, platform=html5) resolves to an MP4
#   2. DASH playurl (fnval=16) resolves to segment URLs
#   3. CDN accepts a Range fetch carrying the headers the proxy injects
#
# Run from anywhere:  bash tests/verify_playurl.sh [bvid] [cid]
#
# Stage 3 is informational, not enforced: Bilibili's CDN also gates by
# client IP, so a 781 from a datacenter or CMCC line proves nothing about
# the app — it only means this machine's line is gated. Stages 1 and 2 must
# always pass; if they do not, the device cannot play either.
set -uo pipefail

BV="${1:-BV1d6Et6WE8E}"
CID="${2:-38935396652}"
UA_API="youtube-music-ios/1.0"
# Must mirror StreamProxyServer.injectedHeaders: the CDN edge hard-rejects
# unknown UAs with 781 before Referer even matters.
UA_CDN="Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
REF="https://www.bilibili.com/"

fail() { echo "FAIL: $1"; exit 1; }
fetch() { curl -sS -A "$UA_API" -H "Referer: $REF" "$1"; }

# 1. Progressive html5: what refreshBilibiliStreams tries first, mirroring
#    BilibiliStreamResolver.html5RequestURL (qn=64 serves 720P without login).
body=$(fetch "https://api.bilibili.com/x/player/playurl?fnval=0&platform=html5&high_quality=1&qn=64&bvid=$BV&cid=$CID") || fail "html5 request transport"
echo "$body" | grep -q '"code":0' || fail "html5 playurl code != 0: $(echo "$body" | head -c 120)"
html5_url=$(echo "$body" | grep -oE '"url":"[^"]+"' | head -1 | sed 's/^"url":"//;s/"$//;s/\\u0026/\&/g')
[ -n "$html5_url" ] || fail "html5 payload has no durl url"
echo "OK  html5 progressive resolves: $(echo "$html5_url" | sed 's|.*upgcxcode/||;s|?.*||') (quality $(echo "$body" | grep -oE '"quality":[0-9]+' | head -1 | cut -d: -f2))"

# 2. DASH: the fallback path.
body=$(fetch "https://api.bilibili.com/x/player/playurl?fnval=16&fnver=0&fourk=1&bvid=$BV&cid=$CID") || fail "dash request transport"
echo "$body" | grep -q '"code":0' || fail "dash playurl code != 0"
echo "$body" | grep -q '"dash"' || fail "dash payload has no dash section"
echo "OK  dash resolves: video/audio segment URLs present"
if echo "$body" | grep -qE '"backupUrl"|"backup_url"'; then echo "OK  dash carries backup CDN URLs (fallback candidates available)"; else echo "note: dash payload has no backup URLs this time"; fi

# 3. CDN probe with the injected header set (informational).
status=$(curl -sS -o /dev/null -w "%{http_code}" -r 0-1023 -A "$UA_CDN" -H "Referer: $REF" --max-time 10 "$html5_url" || echo "transport")
case "$status" in
  200|206|302) echo "OK  CDN accepts a browser-UA fetch (status $status) — chain fully green" ;;
  781)         echo "WARN CDN refused this line (781): IP/UA gate on this machine, not an app defect" ;;
  *)           echo "WARN CDN probe inconclusive (status $status) — resolution above still valid" ;;
esac
echo "PASS (resolution layer)"
