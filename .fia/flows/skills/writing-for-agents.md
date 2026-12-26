# Writing text for agents

Reference for text that an agent executes: a `SKILL.md`, its sibling files, its
`description` and the prompts in this folder. It applies to the lines that a change
adds or rewrites and, in a `description`, to the clauses that it changes. The
repository's own rules are in `CLAUDE.md`, which wins where the two disagree.

Each section ends with a **Test**. A line that fails the test is a fault, named after
the section.

The ideas come from Matt Pocock's
[writing-for-agents](https://github.com/mattpocock/skills/blob/main/skills/productivity/writing-for-agents/SKILL.md)
(MIT licence). This file holds all that a run needs of it.

## Context load

Text costs tokens and attention for as long as it is in the context:

| Text | Who pays for it |
|---|---|
| `description` of a model-invoked skill | every session of every project with the plugin, whether the skill runs or not |
| `SKILL.md` | every run of the skill, to its end |
| sibling file | the runs that open it; the others pay for its pointer |

Progressive disclosure is the move down this table. What every run needs stays in
`SKILL.md`. A branch that only some runs reach goes to a sibling file, behind a
pointer.

**Test.** A new section that only some runs reach is in a sibling file. A sentence
added to an existing rule stays with that rule.

## Pointers

A pointer is a line that names material outside the context and says when to open it.
Its wording decides whether the agent gets there. Give the condition as something the
agent can observe at that point, and put the pointer at the step where the condition
arises: "When `context-lake.sh find` reports a lake, read `context-lake.md`". A
file that agents fail to open needs a better pointer before it needs to be inlined.

**Test.** The line has the file and, when only some runs need it, an observable
condition. "See `x.md` for details" has none.

## Description

A `description` is the pointer to the whole skill. It opens with what the skill does,
in the words that people use to ask for it. Then it gives one trigger per distinct
case. Two phrases for the same case are one trigger. How the skill does its work
belongs in the body.

**Test.** Each clause helps to decide whether to start the skill, or with which
arguments, and no other clause covers the same case.

## Invocation

- **Model-invoked** is the default. The agent and other skills can start the skill, and
  its `description` is always in the context.
- **User-invoked** has `disable-model-invocation: true`. Only a person who types its
  name starts it. Its `description` is out of the context: write it as one line
  for people, who have to remember that the skill exists.

**Test.** For a model-invoked skill, name the other skill, or the plain request of a
person, that makes an agent start it. For a user-invoked one, no other skill starts it.

## Steps and reference

A step is an action, in its order. Reference is a rule, a definition or a fact that the
steps use. A step says what to do and names the rule by its heading. The rule, its
exceptions and its examples stand together under that heading.

**Test.** A rule that two steps use has a heading of its own, and its exceptions are
under it.

## Completion criteria

A step ends in a state that the agent can check: a file exists, a command prints a
value, every item of a list has a row. Ask for all of it: "every changed file has a
verdict" makes the agent do work that "review the changes" does not. With a vague end,
such as "until it is clear", the agent goes on to the next step too early.

**Test.** Name the output, the file or the list that shows that the step is done. A
step that is one command or one read is its own evidence.

## Leading words

A word that the model already knows can carry a behaviour that would take a sentence:
"a red test", "a dry run", "idempotent". Prefer such a word to a new one, define it
only when it means something special here, and repeat the same word each time. The agent
reads a synonym as a second thing.

**Test.** Each concept has one term in the skill, and the change uses it.

## Positive instructions

Name the behaviour that you want: "write one line per issue", rather than "do not write
long reports". Naming the unwanted act makes it more likely. Keep a prohibition for a
hard limit, such as lost data, a leaked credential or an act on somebody else's
project, and say beside it what to do instead.

**Test.** Each "never" or "do not" guards a hard limit and has the action to take
beside it.

## One source per meaning

Each meaning stands in one place, and other places name that place. The environment is
a source too: `--help`, a configuration file and the folder layout say what they say,
and a copy of them goes stale. Copy only what is expensive to look up. A second copy
has to be changed too, and makes the rule look more important than it is.

**Test.** Search the skill's folder for the key nouns of each added rule. Another line
that gives the same instruction, in any words, is the fault: quote both. A step that
names a rule by its heading is a pointer, not a copy.

## No-ops

A sentence earns its place when it changes what the agent does. An instruction that the
agent follows by default ("be careful", "read the file before you edit it"), background
that changes no decision, and a note on what the text said before are no-ops. Delete
the whole sentence. A reason stays when the agent would misapply the rule without it.

**Test.** Name the action that would differ without the sentence. With no such action,
the sentence goes.
