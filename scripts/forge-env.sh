#!/usr/bin/env bash
# Derives the target repository and writes $SCRATCH/forge.env.
#   SCRATCH=<dir> bash forge-env.sh                    target: the origin remote of the current directory
#   SCRATCH=<dir> bash forge-env.sh <url|owner/repo>   target: that repository (CHECKOUT is left empty)
#   bash forge-env.sh --repo <url|owner/repo>          print "<host> <repo>" only, write nothing
# Never prints a remote URL: it can hold a credential.
set -u
only=
[ "${1:-}" = --repo ] && { only=1; shift; }
if [ $# -gt 0 ]; then
  u=$1; CHECKOUT=
  case $u in *://*|*@*:*) ;; */*) u=https://github.com/$u ;; esac
else
  u=$(git remote get-url origin 2>/dev/null) || { echo "no origin remote: run from a clone of the target repository"; exit 1; }
  CHECKOUT=$(git rev-parse --show-toplevel)
fi
case $u in
  *://*) u=${u#*://}; u=${u#*@}; HOST=${u%%/*}; HOST=${HOST%%:*}; REPO=${u#*/} ;;
  *)     u=${u#*@}; HOST=${u%%:*}; REPO=${u#*:} ;;
esac
REPO=${REPO%/}; REPO=${REPO%.git}
[ -n "$only" ] && { printf '%s %s\n' "$HOST" "$REPO"; exit 0; }
: "${SCRATCH:?set SCRATCH to the state directory of the run}"
if [ "$HOST" = github.com ]; then FORGE=github; else FORGE=gitlab; fi
PROJECT_ENC=$(printf '%s' "$REPO" | sed 's#/#%2F#g')
printf 'FORGE=%s\nHOST=%s\nREPO=%s\nPROJECT_ENC=%s\nexport GITLAB_HOST=%s\nCHECKOUT=%q\n' \
  "$FORGE" "$HOST" "$REPO" "$PROJECT_ENC" "$HOST" "$CHECKOUT" > "$SCRATCH/forge.env"
cat "$SCRATCH/forge.env"
case $FORGE in
  github) gh auth status --hostname github.com >/dev/null 2>&1 ;;
  gitlab) glab auth status --hostname "$HOST" >/dev/null 2>&1 ;;
esac && echo authenticated || echo "not authenticated on $HOST"
