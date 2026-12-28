# Changelog

What each version of the `fia` plugin changes for a project that uses it, newest first.

## 0.13.7

- **plugin**: a run of any skill on a plugin older than the public one starts with a line that names both versions and the commands to update, and the README's update steps end with `/reload-plugins` in place of a restart.

## 0.13.6

- **fia-conductor**: on the Factory's own repository, the check of the fresh `:qa` image reads its commit from the registry with the plugin's `scripts/qa-commit.sh`, in seconds and with no download, and retries once a read that fails.

## 0.13.5

- **plugin**: the plugin publishes this changelog, with an entry for each version from 0.12.0 on, and the README links to it from its paragraph on updating.

## 0.13.4

- **fia-conductor**: every wait goes through the plugin's `scripts/wait.sh`, which reads at most 4 times, 30 s apart, so no single call waits long enough for Claude Code to move it to the background.

## 0.13.3

- **fia-todo**: a `Kind: check` follow-up that the build does not run is listed under the PR's `## Follow-ups` heading (was `#### Follow-ups`).

## 0.13.2

- **plugin**: no change for users: a test of the publish.

## 0.13.1

- **fia-conductor**: waits for every CI workflow that applies to a PR or MR, not only the newest run.
- **fia-conductor**: after a merge it waits for the merge commit's push runs and reports any that failed.

## 0.13.0

- **fia-todo**: each issue names the earliest check that would catch its kind of mistake, or why there is none.
- **fia-outer-loop**: each code fix is proposed with its earliest check, and a code finding needs its shift-left level, its "fails without the change" and the prose to delete.
- **fia-conductor**: asks for the earliest check of each Factory fault it fixes or files.
- **fia-consumer**: reports the code fixes filed with no check.

## 0.12.1

- **plugin**: the README's install command is `claude plugin install … --scope project`.

## 0.12.0

- **plugin**: the plugin is developed in the Factory's repository, and this repository is a generated copy that each release replaces.
- **fia-outer-loop**: Factory and plugin findings go to one repository, the Factory's, or `agentictrain/fia-issues` when the login cannot read it, otherwise they are reported as not filed.
