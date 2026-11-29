#!/bin/bash
set -euo pipefail
test -f "$(dirname "$0")/run_simulator_tests.sh"
grep -q '01-listening 02-video 03-lyrics' "$(dirname "$0")/run_simulator_tests.sh"
echo "PASS runner gate"
