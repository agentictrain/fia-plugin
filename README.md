# fia-plugin

This repository is generated. The plugin is developed in the Factory's own
repository, whose CI replaces everything here at each release, so a change
made or proposed here is overwritten. To report a problem with the plugin, run
`/fia-outer-loop`.

A Claude Code marketplace with one plugin, `fia`, for projects that have the
Factory installed. It holds four skills:

- `fia-todo` turns a short description into an issue the Factory planner can
  plan from, with its type and `size:*` label. When the project has a context
  lake, it reads it, follows its links, and asks, recommends and records
  decisions against it. Each round of its interview opens with a table of
  the decisions settled so far, and it files the issue once you confirm the
  final table with one "yes", without showing you the draft. Every issue
  names the earliest check that would catch its kind of mistake (a type, a
  lint rule, a test, a runtime error), or says why there is none, and asks
  to see that check fail without the change.
- `fia-conductor` runs issues through the Factory: trigger, plan, approve,
  build, get CI green, merge, then the follow-ups (those with a `human:*`
  label are left for a human). A `kind:check` follow-up, or a `kind:check`
  issue given to it, is validated on your host instead of by the Factory:
  it runs the check's command with the host's Docker, logins and secrets
  file, on the project and the test projects its docs list (for level 4,
  only the affected scenarios), closes the item when it passes, runs one
  fix through the Factory when it fails, and labels it `human:to-validate`
  only when it cannot run it, its own command is faulty, or the fix did not help, with a comment that
  gives whoever picks it up the tools, the setup, and numbered steps with
  the expected result of each. Each issue runs with its follow-ups in its
  own fresh agent, one at a time, or up to `<n>` at once with
  `parallel:<n>`; on the Factory's own repository no issue is triggered
  while one of the run's merges waits for its `:qa` image. It does its git
  work in worktrees under its scratchpad, so it leaves your checkout on the
  branch and commit it found, and keeps its worklog untracked in `.audit/`.
  Each issue's agent ends by researching what went wrong on its issue, and
  once every agent has ended the run merges those findings across issues
  and files them through `fia-outer-loop`: its question of which findings
  to fix is the only one the run asks. A Factory fault it fixes or files comes
  with the earliest check that would have caught it.
- `fia-outer-loop` turns what went wrong while operating the Factory into
  filed fixes. It collects the errors, confusions and misleading docs of the
  session (or of the latest Factory transcripts), logs each in the project's
  friction log (`.audit/friction.tsv`), researches those that blocked an
  issue or recurred until it knows whether the fix belongs to the Factory, this plugin, the project
  or the environment, proposes a fix in code whenever one is feasible, with the earliest
  check that would have caught its kind of error, warns
  you with the reason when only prose (a skill, a doc, an instruction) can
  fix a finding, asks which to fix, and files each through `fia-todo`.
  It works on the Factory's own repository and on any project the Factory is
  installed on. A finding about the Factory or this plugin goes to the
  Factory's repository. When your login cannot read that one, it goes to
  `agentictrain/fia-issues`, while that one is private and your login can read
  it; otherwise the report lists it as not filed, with the reason. The question
  names the repository. `/fia-outer-loop <findings file>` starts from findings
  already researched, as `fia-conductor` passes them.
- `fia-consumer` drains a queue of the project's own issues, unattended:
  its issues in the `Ready` column of its GitHub Project, leaving the cards
  of other repositories on the board alone, or with `milestone:<title>`
  every open issue of that GitHub or GitLab milestone, until the milestone
  is implemented (a filed finding that blocks one of its issues joins the
  milestone, a prose fix does not join and is left for you, an issue
  still open after its first try gets a second, and the milestone is left
  for you to close). With `parallel:<n>` it
  takes the top `n` as a
  batch and runs the batch through one `fia-conductor` run, `n` issues at
  once; without it, one issue per run. It answers the run's questions for
  you (every finding filed but a prose fix, which it leaves in
  `.audit/prose-findings-<date>.md` for `/fia-outer-loop <that file>`, every
  `fia-todo` recommendation taken), lists the code fixes filed with no
  check, stops
  on the Factory's own repository when a merge's `:qa` image could not be
  verified, and reports each issue with its batch, outcome and the issues
  filed for its findings. On the board, the issues the run itself files wait
  in `Ready` for the next run. When it runs from its own repository's checkout
  and the run's merges leave the skills behind origin, the report names the
  batches that ran on the older text and says to pull the checkout and
  restart Claude Code.

The skills work from a clone of the project. They read the target from its
`origin` remote and use `gh` on github.com and `glab` on any other host,
which they take to be GitLab.

`fia install` in the Factory enables the plugin in the project's
`.claude/settings.json`.

To install it by hand:

```
claude plugin install fia --marketplace agentictrain/fia-plugin --scope project
```

Auto-update is off by default for this marketplace, so a project keeps its
installed version until somebody updates it. To update, run these from the
root of the project, then run `/reload-plugins` in Claude Code. [CHANGELOG.md](CHANGELOG.md) says
what each version changes.

```sh
claude plugin marketplace update fia-plugin
claude plugin update fia@fia-plugin --scope project
```
