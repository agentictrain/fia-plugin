# fia-conductor: on the Factory's own repository

Read when `SELF` is `yes`. The sections, steps and operations this file
names in quotes are `SKILL.md`'s, next to it.

## The `:qa` gate

Issue agents may plan and build at the same time, but none may trigger or
retry an issue while a merge made by this run waits for its `:qa` image.
The gate is the directory `$SCRATCH/qa-gate`, which `mkdir` creates for
one agent only, so whoever holds it is the only one that may trigger,
retry or merge.

- **Take it** (`<Q>` is your issue of the queue, `<I>` the issue you are
  working on, `<what>` `trigger`, `retry` or `merge <mr>`). First read
  `cat "$SCRATCH/qa-gate/owner" 2>/dev/null`: when it names your own `<Q>`,
  you hold the gate already, so rewrite the owner line and go on.
  Otherwise take it, waiting ("Waiting") while another agent holds it:

  ```sh
  wait.sh '^(taken|stuck)$' 'if [ -e "$SCRATCH/qa-gate/stuck" ]; then echo stuck
    elif mkdir "$SCRATCH/qa-gate" 2>/dev/null; then printf "%s %s %s\n" "<Q>" "<I>" "<what>" > "$SCRATCH/qa-gate/owner"; echo taken
    else cat "$SCRATCH/qa-gate/owner"; fi'
  ```

  Run it again until it prints `taken` or `stuck`. Log a `gate` row when
  you take it after a wait, with the owner you waited for. On `stuck`, the
  gate will not open in this run: log a `skip` row for the issue that names
  the owner, leave the issue and any PR or MR as they are, and write your
  result.
- **Release it** with `rm -r "$SCRATCH/qa-gate"`, at once after a trigger
  or a retry, and after a merge only when step 6b releases it (the image is
  verified, or `:qa` is unchanged). Log a `gate` row for a merge's release.
- **Before you write your result**, look at the owner line once more. A
  `trigger` or `retry` hold of yours is released. A `merge` hold of yours
  means a merge whose image you could not verify (a Factory root cause not
  fixed in this run): keep the gate, mark it stuck with
  `touch "$SCRATCH/qa-gate/stuck"`, log a `gate` row, and name it in your
  result under "Factory root causes not fixed".

Every retry, and a check job (`check.md` 7b.3) that starts a Factory run on
a test project, takes the gate as a trigger does: "When the Factory fails",
the one retry of a cancelled run ("Rules"). The job holds it to its exit code.

## 6b. Wait for the fresh `:qa` image

On self, no issue of this run (this agent's next one or another agent's)
may be triggered on an image that lacks this merge.

1. Find the run for the merge commit ("Waiting"):

   ```sh
   wait.sh 'databaseId' 'sha=$(gh pr view <pr> -R "$REPO" --json mergeCommit --jq .mergeCommit.oid); gh run list -R "$REPO" --workflow ci.yml --branch main --event push --limit 5 --json databaseId,headSha,status,conclusion --jq ".[] | select(.headSha==\"$sha\")"'
   ```

   If it prints no row, run it again, for about five minutes in all. `ci.yml`
   filters on paths, so a merge that touches only docs or config starts no run:
   if none appears, check that the merge's files are all outside the
   `on.push.paths` list of `.github/workflows/ci.yml`, log that `:qa` is
   unchanged, release the gate, and go to 6.
2. Wait for its `image` job, not for the run:
   `wait.sh '^completed$' 'gh run view <id> -R "$REPO" --json jobs --jq ".jobs[] | select(.name==\"image\") | .status"'`,
   again until it prints `completed`.
3. Read the conclusion of the image push, which alone decides the gate:

   ```sh
   gh run view <id> -R "$REPO" --json jobs \
     --jq '.jobs[] | select(.name=="image") | .steps[] | select(.name|startswith("Push :qa")) | .conclusion'
   ```

   Log the run ID and the result in an `image` row. On `success`, go to 5.
4. On any other push result, `:qa` still holds the previous image and
   `main` is broken. Keep the gate. Read the failed job's log as in step 5
   and treat it as a Factory failure: fix it through a PR as in "When the
   Factory fails" (never push to `main` directly), then wait for that
   merge's image the same way, and release the gate. Then go to 6.
5. A green push step does not prove that `:qa` still holds that build:
   something outside CI can push over it before the next run pulls it.
   Run the image the Factory's workflow runs and read what it reports:

   ```sh
   img=$(grep -oE '[^[:space:]"]+:qa' .github/workflows/factory.yml | head -1)
   docker run --rm --pull always "$img" version
   ```

   It prints `fia version <branch> (commit <sha>, built <date>)`. The
   branch must be the default branch and the SHA the merge commit's
   (the `headSha` that 1. printed). Log the printed line in an `image` row.
   When both match, release the gate. When either differs, keep the gate and
   treat it as a Factory failure ("When the Factory fails").
6. With the gate released, wait for every push run of the merge commit:
   `wait.sh '^all completed$' 'sha=$(gh pr view <pr> -R "$REPO" --json mergeCommit --jq .mergeCommit.oid); gh run list -R "$REPO" --commit "$sha" --event push --json databaseId,workflowName,status,conclusion --jq "(.[] | [.status, (.conclusion // \"\"), (.databaseId | tostring), .workflowName] | join(\" \")), (if all(.[]; .status == \"completed\") then \"all completed\" else empty end)"'`,
   again until each workflow of `.github/workflows/` whose `push` trigger
   (branches and `paths`) matches the merge's files has a row, and it prints
   `all completed`. A failed job of any of them is a fault of its own
   that neither keeps the gate nor holds the queue: list it, with its log
   line, under "Factory root causes not fixed". Then go to step 7.

## A Factory fault

1. Check whether an open issue already tracks the cause. If it does and
   that issue is size L or larger, do not fix it in this run. Log it,
   handle this issue's PR by hand (step 5), and name the tracking issue in
   your result. For example, Go code that does not compile points at
   the coder lacking a toolchain.
2. Otherwise, branch from `main` in a worktree of its own: `fix/<slug>` in
   `$SCRATCH/wt-fix-<slug>` ("Local trees"). The Factory's workflow runs its `:qa`
   image and its own action at `@main`, and CI pushes `:qa` from `main`
   (`.github/workflows/ci.yml`). So every fix takes effect after its merge,
   and any branch name works (`fix/<slug>`).
3. Commit in the worktree, push from it
   (`git -C "$SCRATCH/wt-fix-<slug>" push origin fix/<slug>:fix/<slug>`),
   and open a PR with a body that states the failure, the evidence (run IDs)
   and the fix. The fix adds the earliest check that would have caught the
   fault, as `<this skill's base directory>/../fia-outer-loop/shift-left.md`
   says, and the body has its output without the fix and with it. Get its CI green as in step 5, working in
   `$SCRATCH/wt-fix-<slug>`, and merge it as in step 6, taking the `:qa`
   gate first unless you hold it already (step 6b's failure keeps it).
   Then remove the worktree and the local `fix/<slug>` branch ("Local
   trees").
4. Wait for the `:qa` image of that merge as in step 6b, which releases
   the gate, before retrying.
5. When the failure was in the PR's or MR's own CI rather than in the
   Factory's run, the retry is step 5's update from the default branch:
   keep the PR or MR open and go on from step 5. Otherwise, retry the
   issue, holding the gate for the retry ("The `:qa` gate": take
   it, retry, release it). Close the failed PR, if there is one, with a comment
   that names the Factory fix, and delete its branch only if this run
   created it. Then start the issue again: remove `factory:error` and add
   `factory:start`, or comment `/factory replan` when the plan is still
   good and only the build failed. Log the retry, and go on from step 2.
