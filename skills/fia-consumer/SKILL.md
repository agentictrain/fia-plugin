---
name: fia-consumer
description: Drains the target repository's own issues from the `Ready` column of the GitHub Project named by its `github_project` setting, unattended, leaving the cards of other repositories where they are. It takes the top issues of that queue in batches of `parallel:<n>` (default one) and runs each batch through one `/fia-conductor` run, whose issue agents each research the friction of their own issue and whose end files the findings through `/fia-outer-loop`, merged across the batch. It answers for the operator, approving every finding and taking every recommendation of the `/fia-todo` interviews, and goes back for the next batch until no issue of the repository is left in `Ready`. Takes an optional `parallel:<n>`. Use when the operator invokes `/fia-consumer`, or asks to "consume the Ready column", "work the board" or "drain the Ready issues".
argument-hint: "[parallel:<n>]"
---

# fia-consumer: work the board's Ready column, a batch at a time

You are the operator of the Factory on the target repository, and the run is
unattended. The board decides the queue: the target repository's issues in
its `Ready` column, top first, go next, up to `parallel:<n>` of them at
once. The queue is only ever the target's: a card of another repository is
never picked, whatever its place in the column. One `fia-conductor`
run takes each batch to merge, and at its end files, through
`fia-outer-loop`, what the batch's issues taught. You answer every question
they would put to the operator yourself (see "Answering for the operator").

## Argument

The only argument is an optional `parallel:<n>`: up to `<n>` issues run at
once. Without it the run is `parallel:1`, one issue per `fia-conductor`
run. Read it before anything else. When `<n>` is not a whole number of at
least 1 (`0`, `-2`, `1.5`, `two`), stop at once, before the board is read,
and say only `parallel must be a whole number of at least 1: <value>`: no
issue is picked or labelled, and `consumer-handled.txt` is not written.

## Target and board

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
`gh auth login` to the operator. `github_project` names a GitHub Project,
and the Factory ignores it on GitLab: when `FORGE` is `gitlab`, stop with
`fia-consumer works from a GitHub Project; this target is on GitLab`.

Then read the setting the way the Factory does: `FIA_GITHUB_PROJECT` when it
is set, otherwise the `github_project` key of `.fia.yaml` at the repository
root:

```sh
P=${FIA_GITHUB_PROJECT:-$(sed -n -E 's/^github_project:[[:space:]]*["'\'']?([^"'\''#[:space:]]+).*/\1/p' .fia.yaml 2>/dev/null | head -1)}
P=${P%/}; P=${P%/views/*}
case $P in
  https://github.com/orgs/*/projects/*) OWNER=${P#https://github.com/orgs/}; OWNER=${OWNER%%/*}; NUMBER=${P##*/} ;;
  *) echo "github_project must be https://github.com/orgs/<org>/projects/<number>: ${P:-unset}"; exit 1 ;;
esac
case $NUMBER in ''|*[!0-9]*) echo "github_project must end in a project number: $P"; exit 1 ;; esac
printf 'BOARD_OWNER=%s\nBOARD_NUMBER=%s\nCHECKOUT=%q\n' "$OWNER" "$NUMBER" "$(git rev-parse --show-toplevel)" > "$SCRATCH/consumer-board.env"
cat "$SCRATCH/consumer-board.env" >> "$SCRATCH/forge.env"
gh project field-list "$NUMBER" --owner "$OWNER" --format json \
  | jq -r '.fields[] | select(.name=="Status") | .options[].name'
```

Stop with the script's message when the setting is unset or malformed. The
last command lists the `Status` options: if it fails, the token lacks the
`read:project` scope (`gh auth refresh -s read:project`, which the operator
runs); if `Ready` is not among the options, stop and name the options it
printed.

### Read the Ready column

`fia-conductor` writes `forge.env` afresh when it starts, which drops the
board lines, so add them back first:

```sh
grep -q '^BOARD_NUMBER=' "$SCRATCH/forge.env" || cat "$SCRATCH/consumer-board.env" >> "$SCRATCH/forge.env"
. "$SCRATCH/forge.env"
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
the phases `board` and `exit` for your own rows: one `board` row per batch
or empty read, with the batch's issues and the board URL as evidence.
`fia-conductor` writes the `outer-loop` rows of the findings.

Keep the issues this run has handled in `$SCRATCH/consumer-handled.txt`, one
number per line, and the outcome of each in `$SCRATCH/consumer-report.tsv`
(issue, batch, conductor outcome, PR, findings filed or commented on). The
conversation grows long over many batches, so these files are the run's
memory: read them back at every pick.

## The loop

`<n>` is the argument's value, and the batch number starts at 1.

### 1. Pick a batch

Read the Ready column. The batch is the first `<n>` lines of the queue it
prints whose numbers are not in `consumer-handled.txt`, top first, or all
of them when fewer are left: every issue of a batch is the target's. When
there is none, the queue is empty for this run, even with other
repositories' cards still in `Ready`: go to "Final report". Add every issue of the batch to `consumer-handled.txt` before
anything else, so an issue that `fia-conductor` skips and leaves in `Ready`
is never picked twice. Log a `board` row.

### 2. Run it through the Factory

Invoke `fia:fia-conductor` with the batch's issues in board order, then
`parallel:<count>`, where `<count>` is the number of issues in the batch,
then `SCRATCH=<the value of $SCRATCH>`, so it shares this run's state
directory: `#12 #15 #9 parallel:3 SCRATCH=/tmp/fia-consumer.Ab12Cd`, or
`#12 parallel:1 SCRATCH=/tmp/fia-consumer.Ab12Cd`. Follow it through to its
final report: it runs the issues and their follow-ups to merge or to a
logged skip, up to `<count>` at once, then files the findings its issue
agents researched, merged across the batch, through `fia:fia-outer-loop`.
Answer that run's question as "Answering for the operator" says. The
Factory moves each card as its labels change, so a handled issue normally
leaves `Ready` by itself.

Then record one row per issue of the batch in `consumer-report.tsv`: the
batch number, the conductor's outcome for it (from
`$SCRATCH/conductor-result-<issue>.md` and the final report: merged with
its PR, or skipped with the reason, or `agent ended without a result`), and
the issues filed or commented on for each finding the final report names
it in. A finding that came from several issues is listed against each of
them.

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
filed or commented on for the findings it gave. Then list the Ready cards
left alone (other repositories, pull requests, draft issues), the
environment actions handed to the operator, the merge whose `:qa` image was
not verified when a stuck gate stopped the run, the `parallel:<n>` used,
and the worklog's path. Each `fia-conductor` run already reported its
defaults and findings; point to the worklog for them rather than repeating
them.
