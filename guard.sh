#!/usr/bin/env bash
# guard.sh - run a command only if no other copy holds the same lock.
# Usage: guard.sh LOCKFILE COMMAND [ARGS...]
# Exit: the command's own status, 75 if skipped because the lock is busy,
#       2 for bad arguments. Requires util-linux flock.
set -u
if [ "$#" -lt 2 ]; then
  echo "usage: $0 LOCKFILE COMMAND [ARGS...]" >&2
  exit 2
fi
lock=$1
shift
flock -n -E 75 "$lock" "$@"
rc=$?
if [ "$rc" -eq 75 ]; then
  printf '%s skipped: %s is busy\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$lock" >&2
fi
exit "$rc"
