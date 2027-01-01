#!/usr/bin/env bash
# Self-contained check for guard.sh. Creates and removes one temp directory.
set -u
cd "$(dirname "$0")/.." || exit 1
lab=$(mktemp -d) || exit 1
trap 'rm -rf -- "$lab"' EXIT
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $1 (got $2, want $3)"; fi; }
bash ./guard.sh >/dev/null 2>&1; check 'no args' $? 2
bash ./guard.sh "$lab/l" true; check 'free lock runs' $? 0
bash ./guard.sh "$lab/l" sh -c 'exit 3'; check 'keeps command status' $? 3
bash ./guard.sh "$lab/l" sleep 3 & bg=$!
sleep 1
bash ./guard.sh "$lab/l" true 2>"$lab/err"; check 'busy lock skips' $? 75
grep -q 'skipped:' "$lab/err"; check 'skip is logged' $? 0
wait "$bg"; check 'first run finished' $? 0
bash ./guard.sh "$lab/l" true; check 'runs again after release' $? 0
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
