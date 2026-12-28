#!/usr/bin/env bash
# The loop of every wait of the skills, so that no skill types a sleep or a count of tries.
#   SCRATCH=<dir> bash wait.sh '<done regex>' '<read command>'
# Loads $SCRATCH/forge.env, so the read command can use $REPO, $PROJECT_ENC and pipes, then runs it
# at most 4 times, 30 s apart, and stops when a line of its output matches the done regex (grep -E).
# Prints the last output and exits 0 either way: when it did not match, the caller runs it again.
# The 3 pauses keep the call far below the 180 s past which Claude Code moves a call to the background.
set -u
: "${SCRATCH:?set SCRATCH to the state directory of the run}"
[ $# -eq 2 ] || { echo "usage: SCRATCH=<dir> bash wait.sh '<done regex>' '<read command>'" >&2; exit 2; }
# shellcheck source=/dev/null
. "$SCRATCH/forge.env"

for try in 1 2 3 4; do
  out=$(eval "$2")
  printf '%s\n' "$out" | grep -qE -- "$1" && break
  [ "$try" -lt 4 ] && sleep 30
done
printf '%s\n' "$out"
exit 0
