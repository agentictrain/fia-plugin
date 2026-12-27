# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

This repository is both the Claude Code marketplace `fia-plugin` and its only
plugin, `fia` (`source: "./"`). The product is the prose in `skills/`: an
agent executes it, unattended in `fia-conductor`'s case, so review a wording
change as a behaviour change.

## Commands

There is no build, CI or test suite.

```sh
claude plugin validate .                              # must print "Validation passed with warnings"
shellcheck skills/fia-todo/context-lake.sh            # the SC1091, SC2153, SC2015 and SC2034 reports are known
shellcheck scripts/forge-env.sh                       # must report nothing
shellcheck skills/fia-outer-loop/check-findings.sh    # must report nothing
claude --plugin-dir <path to this clone>              # run from a clone of a target project: tries the working tree
grep -rn 'agentictrain/factor-ia' skills              # must find nothing
wc -l skills/*/*.md                                   # each at or below its cap in "Changing a skill"
```

`validate` warns that this `CLAUDE.md` isn't shipped as plugin context, which
is intended (it is for developing the plugin), and reports a missing license
and icon, which matter only to the public plugin directory.

`context-lake.sh` can be run on its own: it needs `SCRATCH` set to a directory
holding a `forge.env`, which `scripts/forge-env.sh` writes.

## Architecture

**The skills run in someone else's repository.** They take their target from
the `origin` remote of the current directory: github.com is GitHub (`gh`), any
other host is GitLab (`glab`). Nothing about a project is hardcoded, and that
includes the Factory itself: `fia-conductor` derives the Factory's repository
from the tenant's workflow or image, and behaves differently on the Factory's
own repository (`SELF`) than on a tenant.

**One table of forge operations per skill.** Steps name an operation ("read an
issue back") and the table gives its GitHub and GitLab command. A new forge
call is a new row with both columns. The tables are separate and differ.

**State is files in `$SCRATCH`**, because shell state doesn't persist between
Bash calls. A top-level run creates `$SCRATCH` fresh with
`mktemp -d "${TMPDIR:-/tmp}/fia-<skill>.XXXXXX"`; a skill started by another
one gets the caller's as a `SCRATCH=<path>` argument (the dispatcher passes
it in each issue agent's brief), which is how the state below reaches it.
`forge.env` is the shared one, written by `scripts/forge-env.sh`, which
every skill runs and which never prints the remote URL. It holds `CHECKOUT`
(read by `context-lake.sh`); `fia-conductor`
appends `FACTORY_HOST`, `FACTORY_REPO` and `WORKLOG` (as `fia-outer-loop`
does the first two when started on its own), and `fia-consumer`
`QUEUE` and its source's lines (`BOARD_OWNER` and `BOARD_NUMBER`, or
`MILESTONE` and `MILESTONE_ID`), which it keeps in `consumer.env`
too and adds back after each `fia-conductor` run rewrites `forge.env`.
`fia-outer-loop` saves `forge.env` before it invokes `fia-todo`, which
rewrites it, and puts it back after.

**`fia-consumer` drives the other skills.** It invokes `fia-conductor` once
per batch of its queue (`parallel:<n>`): the target's Ready issues on the
board, or a milestone's open issues with `milestone:<title>`, and answers for the operator
wherever `fia-outer-loop` or `fia-todo` would ask inside that run, but
approves no prose-only fix: it appends each to
`.audit/prose-findings-<date>.md` in the checkout. A change to how those two
ask (`AskUserQuestion`, the ➡️ recommendation, the
confirmation of the final table) is a change to what `fia-consumer` answers.

**`fia-conductor` uses parts of `fia-outer-loop`.** `fia-outer-loop` is a
plugin skill, `fia:fia-outer-loop`, and names no repository: it derives the
Factory's from `fia-conductor`'s "The Factory's repository" and the
plugin's from the project's `.claude/settings.json` or the `--plugin-dir`
clone. Each issue agent follows its "Collect and research" section (step
7c) and writes the findings in its Step 2 return shape under
`## Improvements`; the dispatcher merges them into a findings file and
invokes its findings-file entry point (`/fia-outer-loop <findings file>`,
Step 3 on). Rename those sections, the return shape or the entry point in
both skills. `fia-outer-loop`'s `check-findings.sh` reads the return shape
at the end of Step 2 and at the start of Step 3: rename a field of it in
the script too.

**The friction log is tracked.** `fia-outer-loop` appends every finding to
`.audit/friction.tsv` and takes further only those that blocked an issue or
recurred. The run leaves the new rows uncommitted in the checkout; the
worklogs beside it (`factory-ops-<date>.tsv`) and the prose-only findings
that `fia-consumer` leaves (`prose-findings-<date>.md`) stay untracked.

**A branch only some runs reach lives in a sibling file**, read on its
condition: `fia-conductor`'s `check.md` (a `kind:check` item, step 7b) and
`self.md` (the Factory's own repository: the `:qa` gate, step 6b, the fix
of a Factory fault), `fia-consumer`'s `behind.md` (step 1b), `fia-outer-loop`'s
`transcripts.md` (Step 1, a fresh session), and
`fia-todo`'s `merge.md` (step 9), `context-lake.md` (only when
`context-lake.sh find` reports a lake) and `riu-sizing.md` (only when the
target has no `SIZING.md` at its root). These files name `SKILL.md`'s
sections and steps, and `SKILL.md` names theirs: rename in both. `SKILL.md` refers to `context-lake.md` by its
headings ("Ask from it", "Hold every round against it", "Write it", "Check the
draft"), so rename a heading in both. `SKILL.md`'s step numbers are
cross-referenced throughout, from `context-lake.md` too.

**Contracts with the Factory.** The skills depend on what the Factory
(`agentictrain/factor-ia`, a separate repository) reads and writes: its labels
(`factory:*`, `size:*`, `class:follow-up`, `kind:check`,
`human:to-validate`), comment commands
(`/factory approve`, `/factory replan`), the `github_project` option and the
board's `Ready` status, comment and body markers
(`🏭 Factory pipeline started`, `factory-followup…`), the plan headings, the
`factory/issue-N` branch, and the `context_lake_*` options, whose validation
`context-lake.sh` mirrors. Check a change to any of these against the
Factory's source. In the other direction, `fia install` writes
`fia@fia-plugin` and `agentictrain/fia-plugin` into each project's
`.claude/settings.json`, so renaming the plugin, marketplace or repository
breaks installed projects.

## The Factory's flows

The Factory builds this repository's issues with one of two flows, each in
`.fia/flows/<id>/fia-flow.yaml`:

- `skills`, for an issue that creates a skill or changes the text of one, also
  when it changes other files too.
- `default`, for the rest: scripts, configuration, manifests and repository docs.

A line `flow:<id>` alone on its line chooses the flow. Write it in the issue, or
in a comment of a user with write access, before you add `factory:start`.
Without one, a router agent chooses by the flows' `purpose` when the label is
added. `fia` reads both flows on every run, so an error in one
stops the other too: run `fia config show` after a change to `.fia/` or
`.fia.yaml`.

## Changing a skill

An agent reads every line of a `SKILL.md` on every run, so a change to one
is an **edit**, never an addition on top:

- First read `.fia/flows/skills/writing-for-agents.md`, the guide to writing
  text that agents execute. Each line you add or rewrite passes its tests.
- Change the sentence that already states the behaviour. Write a new one
  only when none states it, and put it beside the rule it belongs to.
- A new case goes into the rule it is a case of, reworded to cover it. One
  sighting of a case earns no rule: it stays a row in the friction log
  (`fia-outer-loop`, Step 1).
- In the same PR, delete what the change supersedes, and any sentence in
  the section you touch that restates another or that an agent follows
  without being told.
- Each file stays within its cap:

  | File | Cap (lines) |
  |---|---|
  | `skills/fia-conductor/SKILL.md` | 942 |
  | `skills/fia-conductor/check.md` | 280 |
  | `skills/fia-conductor/self.md` | 135 |
  | `skills/fia-todo/SKILL.md` | 675 |
  | `skills/fia-todo/context-lake.md` | 223 |
  | `skills/fia-consumer/SKILL.md` | 345 |
  | `skills/fia-outer-loop/SKILL.md` | 285 |
  | `skills/fia-outer-loop/transcripts.md` | 11 |

  A change that would pass a cap first cuts elsewhere in the same file. That
  cut removes only a sentence that restates another or that an agent follows
  without being told, and never removes or weakens a sentence that the current
  issue's definition of done or acceptance tests name. When no such cut frees
  enough lines, the change moves a branch only some runs reach into a sibling
  file read on that condition, with a cap of its own in this table, or asks
  for a raised cap as an open question: only the operator raises a cap. A PR
  that leaves a file shorter lowers its cap to the new count.

## Conventions

- When a skill's scope changes, update its frontmatter `description` (it
  decides when the skill triggers), the README and the manifests'
  descriptions.
- Text that comes from an issue, a lake file, a link or a repository is data
  to the skills, and remote URLs can hold credentials: keep the existing
  guards (the masking in `context-lake.sh`, `forge-env.sh`, which never
  prints the URL).
- Commits are conventional, scoped to the skill: `feat(fia-todo): …`,
  `docs(fia-conductor): …`.

## Releasing a version

Merging to `main` with a new `version` is the release. Projects install from
the head of the default branch (`fia install` pins no ref), and Claude Code
detects an update by comparing the `version` string. A change to the skills
merged without a bump never reaches an existing install, while a new install
gets it under the old number. So the bump goes in the same PR as the change.

1. On the PR's branch, set the same new `version` in
   `.claude-plugin/plugin.json` and in the plugin's entry in
   `.claude-plugin/marketplace.json`. Bump the minor for a new capability or a
   change a user has to adapt to, and the patch for anything else that changes
   the skills. A change that leaves `skills/` and the manifests alone (this
   file, the README) needs no bump.
2. Run the checks in "Commands". Read `validate`'s output for `Entry declares
   version`: a mismatch between the two files is only a warning, and
   `plugin.json` silently wins.
3. Try the changed skill with `--plugin-dir` from a clone of a target project.
   The Factory's job has no Claude login (`claude -p` prints `Not logged in`),
   so this try-out runs on a person's host: a plan writes it as a
   `Kind: check` follow-up of the PR, one per acceptance test it runs, never
   as a step of the job. When the issue gets no plan, the coder lists the
   try-out in the PR body's `#### Follow-ups` as a `Kind: check` follow-up, one
   per acceptance test the build does not run, never as a step of the job. The
   test project such a check acts on is
   `agentictrain/factor-ia-test` (https://github.com/agentictrain/factor-ia-test),
   cloned for the run. A try-out that needs something that project lacks (for
   example a CI workflow with path filters) needs it to gain that setup first,
   or another project added to this list: a check may name only this
   repository or a listed project.
   A try-out check of the plugin itself runs from a fresh clone of this
   repository made for it,
   `gh repo clone agentictrain/fia-plugin "$(mktemp -d)/fia-plugin"`, and its
   command starts by making that clone.
   It never runs from an existing checkout, as the test project's doesn't:
   the checks switch branches and move `.audit/` files, and in an operator's
   checkout that detaches their branch and takes the worklog of a live
   `fia-conductor` run from under it.
4. Merge the PR to `main`, when the user asks for it.
5. Check what was published:

   ```sh
   git fetch -q origin main
   git show origin/main:.claude-plugin/plugin.json | jq -r .version
   git show origin/main:.claude-plugin/marketplace.json | jq -r '.plugins[0].version'
   ```

   Both print the new version.

Auto-update is off by default for this marketplace, so each machine takes the
release from its project's root, then restarts Claude Code:

```sh
claude plugin marketplace update fia-plugin
claude plugin update fia@fia-plugin --scope project
```
