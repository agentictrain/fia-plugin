# fia-todo: merge the todo into an existing issue (step 9)

The step numbers and operations this file names are `SKILL.md`'s, next to
it.

Rewrite the merge target's description so it covers both its original scope
and the todo, in the section structure of step 6. Don't create a new issue
or post a comment.

- **Keep everything the target already says** unless it is wrong or out of
  date: its context, attachments and image links, and every task. Keep
  checked `- [x]` boxes checked. Fold the original text into the matching
  sections, so the todo reads as part of the issue rather than a block at the
  end.
- **Keep its decisions.** Carry over any `### D<n>` it already has, keep their
  numbers, and number the new ones after them. A decision the interview
  reversed is rewritten in place with the new answer, and its `Why` says what
  it replaced. One the context lake contradicts was a branch of the interview
  (`context-lake.md`, "Check the draft").
- **Fix stale details** you notice in the original (line anchors that moved,
  a "separate gap" that is now in scope), and give each fix a ✏️ row of the
  final table.
- **Keep the original request.** Keep the target's `## Original request`
  quote as it is and add the todo's own prompt below it as a second quote,
  separated by a blank line. An older target with no such section gets one
  with the todo's prompt only.
- **Fill missing sections** (an older issue may have no Business benefit,
  Non-goals, Decisions, Definition of done or Acceptance tests) the same way
  as for a new issue: source them, or make them branches of the interview.
- **Propose a new title** when the merged scope outgrows the old one. The
  title row of the final table then shows both, `<old> → <new>`.
- **Set the type** from step 5 for the merged scope, in the type row of the
  final table.
- **Re-size the merged scope** with step 5b, in the size row of the final
  table. The new size replaces any `size:*` label the target has. Its other
  labels (`factory:*`, `human:*` and so on) stay.

**The final table of a merge** (step 4, "Close the interview") has every
decision the rewritten issue will have, the target's old ones included. ✏️
marks a row that differs from the published issue, and 🆕 one that the
published issue does not have. Its confirmation question names the target:
"Shall I rewrite #<n> with these decisions?".

After the "yes" and step 7, update the issue with the same
request pattern as step 10, writing the response to the file steps 11 and 12
read. Read the target first with "read an issue back" into
`$SCRATCH/todo-target-before.json`, then build `$REQ`:

```bash
DESC_FILE="$SCRATCH/todo-description.md"   # the description of step 6
REQ="$SCRATCH/todo-create-req.json"
# GitHub
jq -n --arg title "<confirmed title>" --arg type "<Task|Bug|Feature>" \
  --arg size "<confirmed size:X>" \
  --rawfile body "$DESC_FILE" \
  --slurpfile target "$SCRATCH/todo-target-before.json" \
  '{title: $title, type: $type, body: $body,
    labels: ([$target[0].labels[].name | select(startswith("size:") | not)] + [$size])}' \
  > "$REQ"
# GitLab: tl is the type label from step 5 ("" for none), typelabels every
# label of the project that names a type, so an old one is replaced
jq -n --arg title "<confirmed title>" --arg tl "<type label or empty>" \
  --argjson typelabels '<JSON array of the type labels>' \
  --arg size "<confirmed size:X>" \
  --rawfile body "$DESC_FILE" \
  --slurpfile target "$SCRATCH/todo-target-before.json" \
  '{title: $title, description: $body,
    labels: ([$target[0].labels[] | select(startswith("size:") | not)
              | select(. as $l | $typelabels | index($l) | not)]
             + [$size] + (if $tl == "" then [] else [$tl] end) | join(","))}' \
  > "$REQ"
```

Send it with "update an issue", redirected to
`$SCRATCH/todo-create-resp.json`. `labels` in the update replaces the whole
list, which is why the request carries the target's other labels. On GitHub
with no issue types (step 5), leave `type` out. A `type` or `labels` field that
the API rejects or drops is handled as in step 10. When the login may not edit
the issue, file a new one that links it instead (step 10). Then link the issues
of the linked row (step 11) and verify the issue (step 12) exactly as for a new
issue. Otherwise skip step 10.
