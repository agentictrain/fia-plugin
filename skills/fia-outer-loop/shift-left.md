# Shift left: the earliest check

A fix removes one error. Its check catches the next one of the same kind
while an agent still works, before a person reviews it. Take the first
level that has a feasible check, then the smallest check of that level:

1. `type`: the wrong code does not compile or pass the type checker.
2. `lint`: a linter, or the validation of a configuration or a manifest,
   rejects it.
3. `test`: a test that CI runs fails.
4. `runtime`: a hook, or a clear error from `fia` or a script, stops it.

A check is feasible when the project runs it with the compilers, linters,
test runners and CI that it already has, a new rule or script for them
included. A check that needs a new tool is only named, as an alternative.

The check covers every case of the kind of error that the evidence shows:
a test that fails for any endpoint without a permission check, not only for
the endpoint that lacked one.

With no past error (a feature, a task), the check is the earliest one that
fails when the new behaviour is missing, or when someone later breaks or
forgets it. Each kind of mistake that only a review or a later run would
find gets its own check, and there is at least one. Work that no check can
cover, such as rewording a doc, takes `none` and the reason.

## The lines

- `Shift left: <type|lint|test|runtime>: <the check, and where it runs>`, or
  `Shift left: none: <reason>`.
- `Fails without the change: <the command, and the failure it must show>`,
  left out after `Shift left: none`.
- In a finding, `Prose to delete: <file:line, or none>`: each instruction in
  the check's repository (a line of a `CLAUDE.md`, a skill, a doc) that the
  check makes redundant. The change that adds the check deletes it.

A check counts once it has been seen to fail without the change and to pass
with it, with both outputs in the PR or MR.
