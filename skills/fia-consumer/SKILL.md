---
name: fia-consumer
description: Works a queue of the target repository's own issues to the end, unattended. The queue is either its issues in the `Ready` column of the GitHub Project named by its `github_project` setting (other repositories' cards stay where they are), or with `milestone:<title>` every open issue of that GitHub or GitLab milestone, until the milestone is implemented. It takes the top issues of the queue in batches of `parallel:<n>` (default one) and runs each batch through one `/fia-conductor` run, whose issue agents each research the friction of their own issue and whose end files the findings through `/fia-outer-loop`, merged across the batch. It answers for the operator, approving every finding and taking every recommendation of the `/fia-todo` interviews, and goes back for the next batch until the queue is empty. Takes an optional `milestone:<title>` and `parallel:<n>`. Use when the operator invokes `/fia-consumer`, or asks to "work the board", "drain the Ready issues" or "implement the milestone".
argument-hint: "[milestone:<title>] [parallel:<n>]"
---

# fia-consumer: work a queue of the target's issues, a batch at a time

You are the operator of the Factory on the target repository, and the run is
unattended. The queue is only ever the target's own issues, from one of two
sources:

- **board**, without `milestone:`: the target's issues in the `Ready` column
  of its GitHub Project, top first. A card of another repository is never
  picked, whatever its place in the column.
- **milestone**, with `milestone:<title>`: every open issue of that
  milestone in the target, oldest first, on GitHub or GitLab. The run goes
  on until the milestone has no open issue left, or every one left has had
  its two tries.

Up to `parallel:<n>` issues of the queue go at once. One `fia-conductor`
run takes each batch to merge, and at its end files, through
`fia-outer-loop`, what the batch's issues taught. You answer every question
they would put to the operator yourself (see "Answering for the operator").

## Arguments

Two optional arguments, in any order. Read them before anything else.

- `milestone:<title>`: the queue is the milestone's open issues instead of
  the board. Quote a title with spaces: `milestone:"Release 2.0"`. The
  title matches the milestone's exactly.
- `parallel:<n>`: up to `<n>` issues run at once. Without it the run is
  `parallel:1`, one issue per `fia-conductor` run. When `<n>` is not a whole
  number of at least 1 (`0`, `-2`, `1.5`, `two`), stop at once, before the
  queue is read, and say only
  `parallel must be a whole number of at least 1: <value>`: no issue is
  picked or labelled, and `consumer-handled.txt` is not written.

## Target and queue

`$SCRATCH` is the run's state directory. When the invocation's arguments
hold `SCRATCH=<path>` (another skill of this plugin started you, and shares
its state with you through it), use that path. Otherwise create a fresh one
once, before anything else, and say its path to the operator:

```sh
SCRATCH=$(mktemp -d "${TMPDIR:-/tmp}/fia-consumer.XXXXXX") && echo "$SCRATCH"
```

Shell state does not persist between Bash calls, so set
`SCRATCH=<that path>` and run `. "$SCRATCH/forge.env"` at the start of
every command that uses the forge.

Before the first action, derive the target from the `origin` remote of the
current directory. This never prints the remote URL, which can hold a
credential:

```sh
u=$(git remote get-url origin) || { echo "no origin remote: run from a clone of the target repository"; exit 1; }
case $u in
  *://*) u=${u#*://}; u=${u#*@}; HOST=${u%%/*}; HOST=${HOST%%:*}; REPO=${u#*/} ;;
  *)     u=${u#*@}; HOST=${u%%:*}; REPO=${u#*:} ;;
esac
REPO=${REPO%/}; REPO=${REPO%.git}
if [ "$HOST" = github.com ]; then FORGE=github; else FORGE=gitlab; fi
PROJECT_ENC=$(printf '%s' "$REPO" | sed 's#/#%2F#g')
printf 'FORGE=%s\nHOST=%s\nREPO=%s\nPROJECT_ENC=%s\nexport GITLAB_HOST=%s\n' \
  "$FORGE" "$HOST" "$REPO" "$PROJECT_ENC" "$HOST" > "$SCRATCH/forge.env"
cat "$SCRATCH/forge.env"
case $FORGE in
  github) gh auth status --hostname github.com >/dev/null 2>&1 ;;
  gitlab) glab auth status --hostname "$HOST" >/dev/null 2>&1 ;;
esac && echo authenticated || echo "not authenticated on $HOST"
```

If the check says `not authenticated`, stop with that message and leave
`gh auth login` (or `glab auth login`) to the operator.

`consumer.env` holds this run's queue, and goes into `forge.env` with it.
Start it with the checkout, then add the lines of the queue's source below:

```sh
printf 'CHECKOUT=%q\n' "$(git rev-parse --show-toplevel)" > "$SCRATCH/consumer.env"
```

### Forge operations

The milestone's steps name an operation from this table. Run the column of
`$FORGE`. In the table, `\|` is a plain shell `|`.

| Operation | GitHub | GitLab |
|---|---|---|
| find the milestone | `gh api --paginate "repos/$REPO/milestones?state=all&per_page=100" \| jq -r --arg t "$MILESTONE" '.[] \| select(.title == $t) \| "\(.number)\t\(.state)\t\(.html_url)"'` | `glab api --paginate "projects/$PROJECT_ENC/milestones?include_ancestors=true&per_page=100" \| jq -r --arg t "$MILESTONE" '.[] \| select(.title == $t) \| "\(.id)\t\(.state)\t\(.web_url)"'` (a group's milestone included) |
| add issue `<f>` to the milestone | `gh issue edit <f> -R "$REPO" --milestone "$MILESTONE"` | `glab api --method PUT "projects/$PROJECT_ENC/issues/<f>"` with `{"milestone_id": <MILESTONE_ID>}` |
| list the milestone's open issues, oldest first | `gh issue list -R "$REPO" --milestone "$MILESTONE" --state open --limit 1000 --json number,title,createdAt --jq 'sort_by(.createdAt)[] \| "\(.number)\t\(.title)"'` | `glab api --paginate "projects/$PROJECT_ENC/issues?state=opened&milestone=$(jq -rn --arg t "$MILESTONE" '$t\|@uri')&order_by=created_at&sort=asc&per_page=100" \| jq -r '.[] \| "\(.iid)\t\(.title)"'` |

### The board

Without `milestone:`, the queue is the board. `github_project` names a
GitHub Project, and the Factory ignores it on GitLab: when `FORGE` is
`gitlab`, stop with
`fia-consumer works from a GitHub Project on GitLab only with milestone:<title>`.

Read the setting the way the Factory does: `FIA_GITHUB_PROJECT` when it is
set, otherwise the `github_project` key of `.fia.yaml` at the repository
root:

```sh
P=${FIA_GITHUB_PROJECT:-$(sed -n -E 's/^github_project:[[:space:]]*["'\'']?([^"'\''#[:space:]]+).*/\1/p' .fia.yaml 2>/dev/null | head -1)}
P=${P%/}; P=${P%/views/*}
case $P in
  https://github.com/orgs/*/projects/*) OWNER=${P#https://github.com/orgs/}; OWNER=${OWNER%%/*}; NUMBER=${P##*/} ;;
  *) echo "github_project must be https://github.com/orgs/<org>/projects/<number>: ${P:-unset}"; exit 1 ;;
esac
case $NUMBER in ''|*[!0-9]*) echo "github_project must end in a project number: $P"; exit 1 ;; esac
printf 'QUEUE=board\nBOARD_OWNER=%s\nBOARD_NUMBER=%s\n' "$OWNER" "$NUMBER" >> "$SCRATCH/consumer.env"
cat "$SCRATCH/consumer.env" >> "$SCRATCH/forge.env"
gh project field-list "$NUMBER" --owner "$OWNER" --format json \
  | jq -r '.fields[] | select(.name=="Status") | .options[].name'
```

Stop with the script's message when the setting is unset or malformed. The
last command lists the `Status` options: if it fails, the token lacks the
`read:project` scope (`gh auth refresh -s read:project`, which the operator
runs); if `Ready` is not among the options, stop and name the options it
printed.

### The milestone

With `milestone:<title>`, the queue is the milestone, on either forge. Add
it to `consumer.env`, with the title quoted for the shell, and run
"find the milestone" in the same command:

```sh
printf 'QUEUE=milestone\nMILESTONE=%q\n' '<title>' >> "$SCRATCH/consumer.env"
cat "$SCRATCH/consumer.env" >> "$SCRATCH/forge.env"
. "$SCRATCH/forge.env"
# then "find the milestone"
```

When it prints nothing, stop with `no milestone "<title>" in <REPO>`.
Otherwise add its id (the first column) to both files,
`printf 'MILESTONE_ID=%s\n' <id> | tee -a "$SCRATCH/consumer.env" >> "$SCRATCH/forge.env"`,
and keep its URL for the `milestone` rows. A closed milestone is
worked the same: its open issues are the queue.

### Read the queue

`fia-conductor` writes `forge.env` afresh when it starts, which drops the
queue's lines, so every read adds them back first:

```sh
grep -q '^QUEUE=' "$SCRATCH/forge.env" || cat "$SCRATCH/consumer.env" >> "$SCRATCH/forge.env"
. "$SCRATCH/forge.env"
```

With a milestone, then "list the milestone's open issues, oldest first".
The lines it prints are the queue, read afresh at every pick: an issue
added to the milestone during the run joins it, and one closed or moved out
leaves it.

With the board, then:

```sh
gh project item-list "$BOARD_NUMBER" --owner "$BOARD_OWNER" --limit 1000 --format json > "$SCRATCH/board.json"
jq -r --arg repo "$REPO" '.items[]
  | select(.status == "Ready" and .content.type == "Issue"
           and ((.content.repository // "") | ascii_downcase) == ($repo | ascii_downcase))
  | "\(.content.number)\t\(.content.title)"' "$SCRATCH/board.json"
```

The lines it prints are the queue: the target's issues in `Ready`, in the
board's own order, so the first line is the top. GitHub matches repository
names case-insensitively, and so does the filter. A Project can hold the
cards of several repositories: the column's cards of other repositories, its
pull requests and its draft issues are not this run's. Leave them where they
are and count them for the final report.

## Worklog and state

Write to the worklog `fia-conductor` keeps
(`$CHECKOUT/.audit/factory-ops-<date>.tsv`, untracked in the operator's
checkout and never committed, with its columns and its `wl` helper), with
the phases `board` or `milestone` (the queue's source) and `exit` for your
own rows: one row in the source's phase per batch or empty read, with the
batch's issues and the board's or milestone's URL as evidence.
`fia-conductor` writes the `outer-loop` rows of the findings.

Keep the issues this run has handled in `$SCRATCH/consumer-handled.txt`, one
number per line, the milestone's issues tried a second time in
`$SCRATCH/consumer-retried.txt`, and the outcome of each try in
`$SCRATCH/consumer-report.tsv` (issue, batch, conductor outcome, PR,
findings filed or commented on). The conversation grows long over many
batches, so these files are the run's memory: read them back at every pick.
The batches that ran on skill text behind origin's go in
`$SCRATCH/consumer-behind.txt` (step 1b).

## The loop

`<n>` is the `parallel:` value, and the batch number starts at 1.

### 1. Pick a batch

Read the queue. The batch is the first `<n>` of its issues whose numbers are
not in `consumer-handled.txt`, top first, or all of them when fewer are
left: every issue of a batch is the target's. Add every issue of the batch
to `consumer-handled.txt` before anything else, so an issue that
`fia-conductor` skips and leaves in the queue is not picked again as new.

With a milestone, when every issue of the queue is in
`consumer-handled.txt`, the batch is a retry: the first `<n>` of them not
in `consumer-retried.txt`. Each is still open after its first try, so give
it its second, and add it to `consumer-retried.txt` before anything else.
An issue gets two tries at most.

When there is no batch, the queue is done for this run (with the board,
even with other repositories' cards still in `Ready`): go to "Final
report". Otherwise log a row in the source's phase, and mark a retry in it.

### 1b. Is the plugin's own text behind origin?

Only when the plugin runs from a clone of the target inside `$CHECKOUT`:
its base directory (the one Claude Code gives this skill,
`<clone>/skills/fia-consumer`) is under `$CHECKOUT`, and that clone's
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
  a=$(git -C "$CHECKOUT" rev-parse HEAD:skills 2>/dev/null)
  b=$(git -C "$CHECKOUT" rev-parse "$D:skills" 2>/dev/null)
  if [ -n "$a" ] && [ -n "$b" ] && [ "$a" != "$b" ]; then
    v1=$(git -C "$CHECKOUT" show HEAD:.claude-plugin/plugin.json | jq -r .version)
    v2=$(git -C "$CHECKOUT" show "$D:.claude-plugin/plugin.json" | jq -r .version)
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

### 2. Run it through the Factory

Invoke `fia:fia-conductor` with the batch's issues in queue order, then
`parallel:<count>`, where `<count>` is the number of issues in the batch,
then `SCRATCH=<the value of $SCRATCH>`, so it shares this run's state
directory: `#12 #15 #9 parallel:3 SCRATCH=/tmp/fia-consumer.Ab12Cd`, or
`#12 parallel:1 SCRATCH=/tmp/fia-consumer.Ab12Cd`. Follow it through to its
final report: it runs the issues and their follow-ups to merge or to a
logged skip, up to `<count>` at once, then files the findings its issue
agents researched, merged across the batch, through `fia:fia-outer-loop`.
Answer that run's question as "Answering for the operator" says. A merged
issue closes, which takes it out of a milestone's queue; on the board, the
Factory moves each card as its labels change, so a handled issue normally
leaves `Ready` by itself.

Then record one row per issue of the batch in `consumer-report.tsv`: the
batch number, the conductor's outcome for it (from
`$SCRATCH/conductor-result-<issue>.md` and the final report: merged with
its PR, or skipped with the reason, or `agent ended without a result`), and
the issues filed or commented on for each finding the final report names
it in. A finding that came from several issues is listed against each of
them. A retried issue gets a row for each try.

### 2b. Blockers join the milestone

With a milestone, sort each finding of the batch's run that was filed or
commented on in the target: a **blocker** or a nice-to-have. A finding is a
blocker when a milestone issue of the batch cannot reach its goal without
its fix: the issue was left open because of it (its skip reason in
`conductor-result-<issue>.md` names it), or it shows that a merged issue's
goal is not met. Every other finding is a nice-to-have, such as friction
that slowed a run whose issue merged with its goal met, and stays out of
the milestone.

Add each blocker to the milestone ("add issue `<f>` to the milestone"), and
log a `milestone` row `#F: added to milestone` whose `why` names the
milestone issue it blocks. The next read of the queue takes it as a new
issue, and new issues go before retries (step 1), so the blocker is worked
before the issue it blocked gets its second try. A blocker filed outside
the target (on the Factory's or the plugin's repository) cannot join the
milestone: log it, and list it in the final report against the issue it
blocks.

### 3. A stuck `:qa` gate stops the run

On the Factory's own repository, a merge whose `:qa` image `fia-conductor`
could not verify leaves `$SCRATCH/qa-gate/stuck`, and the next
`fia-conductor` run would clear the gate and could trigger on an image that
lacks that merge. So check it after every run:

```sh
[ -e "$SCRATCH/qa-gate/stuck" ] && cat "$SCRATCH/qa-gate/owner"
```

When it prints the owner line, pick no further batch: log an `exit` row
that names the merge (`<Q> <I> merge <mr>`), and go to "Final report".

### 4. Next

Add one to the batch number, and go to step 1.

## Answering for the operator

`fia-conductor` runs unattended but for one question, at the end of each
run: `fia-outer-loop`'s "Ask which to fix", about the findings of the
batch. `fia-outer-loop` and `fia-todo` are written for an operator at the
keyboard: wherever they would call `AskUserQuestion` or stop to wait for an
answer, you give the answer yourself and carry on in the same turn.

- **`fia-outer-loop`, "Ask which to fix"**: approve every finding, each with
  the option it offers: file the fix; comment the evidence on the existing
  issue; file the follow-up investigation of an `unresolved` finding; file
  the troubleshooting entry of an environment finding. An environment
  finding's operator action is not yours to take: list it in the final
  report.
- **`fia-todo`, every interview round**: answer each question with its ➡️
  recommendation, the merge question included. A question with no
  recommendation takes the answer you would recommend from the findings.
  This replaces `fia-outer-loop`'s rule that its own research must not
  answer `fia-todo`: the recommendations come from `fia-todo`'s research.
- **`fia-todo`, closing the interview and the draft**: confirm the summary of
  decisions, and approve the draft as presented (step 7).

Log each answer you give as a `default` row in the worklog, as
`fia-conductor` does for its own defaults (`fia-todo <repo>: Q3 took the
recommendation`).

Never ask the operator anything, and an action the rules of `fia-conductor`
forbid is logged as `skip` and the loop goes on.

## Final report

One table, from `consumer-report.tsv`: batch, issue, title, the conductor's
outcome (merged with its PR, or skipped with the reason), and the issues
filed or commented on for the findings it gave.

When `$SCRATCH/consumer-behind.txt` has rows, add a line: these batches
(with their issues, from `consumer-report.tsv`) ran on skill text older than
origin's, with the checkout's and origin's versions; the skill changes the
run merged apply only after the operator pulls the checkout and restarts
Claude Code. With no rows, no such line.

With a milestone, read its open issues once more. When none is left, say
the milestone is implemented, with its URL; closing it is the operator's.
Otherwise say it is not, and list each open issue with the outcome of its
last try and the blockers filed for it outside the target. List the
blockers added to the milestone, each with the issue it blocked.

With the board, list the Ready cards left alone (other repositories, pull
requests, draft issues).

Then the environment actions handed to the operator, the merge whose `:qa`
image was not verified when a stuck gate stopped the run, the
`parallel:<n>` used, and the worklog's path. Each `fia-conductor` run
already reported its defaults and findings; point to the worklog for them
rather than repeating them.
