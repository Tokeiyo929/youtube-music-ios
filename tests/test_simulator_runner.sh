#!/bin/bash
set -euo pipefail
test -f "$(dirname "$0")/run_simulator_tests.sh"
grep -q '01-listening 02-video 03-lyrics' "$(dirname "$0")/run_simulator_tests.sh"
# An unlisted marker never gets an ack and eventually stalls every later capture.
runner="$(dirname "$0")/run_simulator_tests.sh"
probe="$(dirname "$0")/../ios/App/App/MusicHomeView+Smoke.swift"
names=$(sed -n 's/.*argument=-autoSmoke; names="\([^"]*\)".*/ \1 /p' "$runner")
markers=$(sed -n 's/.*TestHarness.waitForAck("\([0-9][^"]*\)".*/\1/p' "$probe" | sort -u)
test -n "$markers"
for marker in $markers; do
  case "$names" in
    *" $marker "*) ;;
    *) echo "Missing smoke capture for $marker" >&2; exit 1 ;;
  esac
done
echo "PASS runner gate"
