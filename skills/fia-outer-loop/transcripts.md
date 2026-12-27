# Collect from transcripts

Read by `SKILL.md`'s Step 1 when the conversation it runs in has no Factory
work in it (a fresh session).

Ask the operator which sessions to read, offering the latest transcripts of
the Factory projects (`ls -t ~/.claude/projects/*/*.jsonl | head`, keeping
the directories of the current project, of clones of the Factory's and the
plugin's repositories, and of other projects the Factory is installed on).
Read transcripts with `jq`. Do not read them whole into context. They are
the source of the findings of Step 1.
