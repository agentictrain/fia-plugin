#!/usr/bin/env bash
# Reads the commit of a published image from its registry, with no pull.
#   bash qa-commit.sh <image> <sha>
# Prints the label org.opencontainers.image.revision of <image>, which CI sets from the commit it built.
# Exits 0 when it is <sha>, 1 when it is another commit or cannot be read (each says which on stderr).
set -u
[ $# -eq 2 ] || { echo "usage: bash qa-commit.sh <image> <sha>" >&2; exit 2; }

got=$(docker buildx imagetools inspect "$1" --format '{{index .Image.Config.Labels "org.opencontainers.image.revision"}}' 2>&1)
rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$got" | grep -qxE '[0-9a-f]{40}'; then
  echo "cannot read the commit of $1 (no org.opencontainers.image.revision label, or the registry failed): $got" >&2
  exit 1
fi
printf '%s\n' "$got"
if [ "$got" != "$2" ]; then
  echo "$1 holds commit $got, not $2" >&2
  exit 1
fi
