#!/bin/bash
set -euo pipefail
udid=$1
mode=$2
case "$mode" in
  smoke) argument=-autoSmoke; names="01-listening 02-video 03-lyrics" ;;
  autotest) argument=-autoTest; names= ;;
  *) exit 1 ;;
esac
bundle=com.example.youtubeMusic
container=$(xcrun simctl get_app_container "$udid" "$bundle" data)
directory="$container/Library/Caches/tmp/$mode"
mkdir -p "$directory" "$mode"
rm -f "$directory"/done.txt "$directory"/result.txt "$directory"/now-* "$directory"/ack-*
xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
xcrun simctl launch --console "$udid" "$bundle" "$argument" > "$mode-console.txt" 2>&1 &
pid=$!
for ((second=0; second<180; second++)); do
  for name in $names; do
    if [ -f "$directory/now-$name" ] && [ ! -f "$directory/ack-$name" ]; then
      # The launch can lose the foreground race against SpringBoard on a
      # fresh boot: the app runs, writes its markers, yet its UI never
      # reaches the screen and screenshots capture the home screen. A
      # second simctl launch does not reliably foreground a running
      # instance, so open the app's own URL scheme instead — SpringBoard
      # activates the existing process, keeping its adopted catalog state.
      xcrun simctl openurl "$udid" "youtubemusic://capture" >/dev/null 2>&1 || true
      sleep 1
      xcrun simctl io "$udid" screenshot "$mode/$name.png"
      : > "$directory/ack-$name"
    fi
  done
  [ -f "$directory/done.txt" ] && break
  sleep 1
done
test -f "$directory/done.txt"
test "$(cat "$directory/done.txt")" = PASS
grep -qx 'RESULT: ALL PASS' "$directory/result.txt"
for name in $names; do test -s "$mode/$name.png"; done
# The app may keep the SwiftUI run loop alive after writing the evidence files.
# Evidence completion is the contract for this runner, so terminate that test-only process.
if kill -0 "$pid" 2>/dev/null; then kill "$pid" 2>/dev/null || true; fi
wait "$pid" 2>/dev/null || true
cat "$directory/result.txt"
