# fia-consumer: is the plugin's own text behind origin? (step 1b)

Only when the plugin runs from a clone of the target inside `$CHECKOUT`:
its base directory (the one Claude Code gives this skill, `skills/fia-consumer`
in the plugin's folder of that clone) is under `$CHECKOUT`, and that clone's
`origin` is the target. Merging the queue's issues then changes the skills,
while Claude Code keeps following the checkout's text, which "Local trees"
of `fia-conductor` forbids the run to pull. On any other target, or from a
marketplace install (outside `$CHECKOUT`), skip this step without a word.
Run it once per batch, after the batch's row is logged, with `B` set to the
base directory and the `wl` helper of `fia-conductor` defined:

```sh
SCRATCH=<path>; . "$SCRATCH/forge.env"; . "$SCRATCH/consumer.env"
B=<the skill's base directory>
T=$(git -C "$B" rev-parse --show-toplevel 2>/dev/null)
case $T/ in "$CHECKOUT"/*) ;; *) T= ;; esac
u=$(git -C "$B" remote get-url origin 2>/dev/null) || u=
case $u in
  *://*) u=${u#*://}; u=${u#*@}; H=${u%%/*}; H=${H%%:*}; R=${u#*/} ;;
  *)     u=${u#*@}; H=${u%%:*}; R=${u#*:} ;;
esac
R=${R%/}; R=${R%.git}
if [ -n "$T" ] && [ "$H" = "$HOST" ] \
   && [ "$(printf %s "$R" | tr A-Z a-z)" = "$(printf %s "$REPO" | tr A-Z a-z)" ] \
   && git -C "$CHECKOUT" fetch -q origin 2>/dev/null; then
  D=$(git -C "$CHECKOUT" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)
  for d in "$D" origin/main origin/master; do
    [ -n "$d" ] && git -C "$CHECKOUT" rev-parse -q --verify "$d^{commit}" >/dev/null && { D=$d; break; }
  done
  F=$(git -C "$B" rev-parse --show-prefix); F=${F%skills/fia-consumer/}
  a=$(git -C "$CHECKOUT" rev-parse "HEAD:${F}skills" 2>/dev/null)
  b=$(git -C "$CHECKOUT" rev-parse "$D:${F}skills" 2>/dev/null)
  if [ -n "$a" ] && [ -n "$b" ] && [ "$a" != "$b" ]; then
    v1=$(git -C "$CHECKOUT" show "HEAD:${F}.claude-plugin/plugin.json" | jq -r .version)
    v2=$(git -C "$CHECKOUT" show "$D:${F}.claude-plugin/plugin.json" | jq -r .version)
    sha=$(git -C "$CHECKOUT" rev-parse --short HEAD)
    wl "$QUEUE" "skills behind origin: checkout $v1 at $sha, origin $v2" "<why>" "<the batch's issues>" "<the board's or milestone's URL>"
    printf '%s\t%s\t%s\t%s\n' "<batch number>" "$v1" "$sha" "$v2" >> "$SCRATCH/consumer-behind.txt"
  fi
fi
```

`fetch` only updates the remote-tracking refs: it is not a pull, and the run
still never switches, pulls or merges in the checkout. A fetch or compare
that fails is not an error: log nothing. When the trees are equal, log
nothing. Either way go on with the batch: the later batches, and the briefs
`fia-conductor` fills from the checkout's text, keep following that text
until the operator pulls the checkout and restarts Claude Code.
