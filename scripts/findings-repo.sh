#!/usr/bin/env bash
# Settles, once per run, where the findings about the Factory and this plugin are filed.
#   SCRATCH=<dir> bash findings-repo.sh
# Reads FACTORY_HOST and FACTORY_REPO from $SCRATCH/forge.env (without them the Factory's repository is
# unknown), appends FINDINGS_HOST, FINDINGS_REPO and FINDINGS_NOTE to it, and prints them:
#   the Factory's repository     when this login can read it
#   agentictrain/fia-issues      otherwise, when this login can read it and it is private
#   an empty FINDINGS_REPO       otherwise: file nothing, for the reason in FINDINGS_NOTE
# When forge.env has them already, it only prints them.
# Exit 1: a forge did not answer. Nothing is settled, and a later run of the script tries again.
set -u
: "${SCRATCH:?set SCRATCH to the state directory of the run}"
. "$SCRATCH/forge.env"

# visibility <host> <repo>: sets V. Returns 1 when this login cannot read the repository. Exits when the
# forge gives no answer to that.
visibility() {
  local out err=$SCRATCH/findings-repo.err
  if [ "$1" = github.com ]; then
    gh auth token --hostname github.com >/dev/null 2>&1 || return 1
    out=$(gh api "repos/$2" 2>"$err")
  else
    out=$(GITLAB_HOST=$1 glab api "projects/$(printf '%s' "$2" | sed 's#/#%2F#g')" 2>"$err")
  fi && V=$(printf '%s' "$out" | jq -er .visibility 2>/dev/null) && return 0
  out=$(cat "$err")
  case $out in
    *'rate limit'*) ;;
    *'(HTTP 404)'*|*'(HTTP 403)'*) return 1 ;;
  esac
  echo "cannot tell whether this login can read $2 on $1: $(printf '%s' "$out" | tr -s '[:space:]' ' ' | tail -c 300)" >&2
  exit 1
}

settle() { printf 'FINDINGS_HOST=%s\nFINDINGS_REPO=%s\nFINDINGS_NOTE=%q\n' "$1" "$2" "$3" >> "$SCRATCH/forge.env"; }

if ! grep -q '^FINDINGS_REPO=' "$SCRATCH/forge.env"; then
  fallback=agentictrain/fia-issues
  if [ -n "${FACTORY_REPO:-}" ] && visibility "$FACTORY_HOST" "$FACTORY_REPO"; then
    settle "$FACTORY_HOST" "$FACTORY_REPO" ""
  else
    note="this login cannot read ${FACTORY_REPO:-the repository of the Factory, which is unknown}"
    if ! visibility github.com "$fallback"; then
      gh auth token --hostname github.com >/dev/null 2>&1 || note="gh has no login on github.com (gh auth login): $note"
      settle "" "" "$note, nor $fallback"
    elif [ "$V" != private ]; then
      settle "" "" "$note, and $fallback is $V"
    else
      settle github.com "$fallback" "$note"
    fi
  fi
fi
. "$SCRATCH/forge.env"
printf 'FINDINGS_HOST=%s\nFINDINGS_REPO=%s\nFINDINGS_NOTE=%s\n' "$FINDINGS_HOST" "$FINDINGS_REPO" "$FINDINGS_NOTE"
