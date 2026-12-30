# Step 4: judgement

2026-12-31. It judges the three steps before: [lexer](1-lexer.md),
[parser](2-parser.md), [layout](3-layout.md). The questions are those of
[the design](../docs/design.md#the-judgement-after-step-3). It was written by an
agent of the same model that did the steps. What follows from it for the language
is a proposal; the maintainer decides.

## In short

- **AI agents can write a program of this size in Chidoli.** 3,436 lines, with no
  known difference from the official formatter.
- **The compiler rejected little, and its messages were enough.** Three steps and
  three changes by readers had four runs that were rejected, never two in a row.
- **The language costs detours, not failures.** Two of them occur in games and other
  samples too, and are proposed for the language.
- **The hard part of a compiler is not tried yet.** Checking types and rules, and
  writing C, are most of the official compiler.

## What was measured

| | Lexer | Parser | Layout |
| --- | --- | --- | --- |
| Runs until the new code was accepted | 2 | 1, after about 480 short trials of the syntax | 2 |
| Error codes on the way | E1009 | none | E5009 |
| Test files that differ, first comparison | 0 of 5,022 | 0 of 5,022 | 1,923 of 5,022 |
| Test files that differ, last comparison | 0 | 0 | 0 |
| Known bugs in the Chidoli code | 1 | 1 | 2 |
| Change by a reader: runs until accepted | 1 | 2 | 2 |
| Change by a reader: inputs it did not know | 28 of 28 | 33 of 33 | 33 of 33 |

The 1,923 have one cause, a row of a token compared with a row of a node.

## Were the difficulties those of the language, its messages, or the task?

- **Messages: no.** No message misled an author or a reader. Each of the rejected runs
  was repaired at the next one.
- **Task: mostly.** The hardest parts were which error comes at which token, and which
  line starts a statement. They would be the same in any language. Tests that tested
  nothing cost more care than the Chidoli code did.
- **Language: detours.** They cost lines and names more than runs of the compiler: 26
  extra `let` for E5009 and 35 for values that nobody uses, in the parser alone.

**Do the safety rules help?** Of the four bugs, one was found by the compiler
(`'\r'`), one by the author's own reading, two by comparison with the official
formatter. The bug found by reading would have written past the room for the nodes;
the language made it a stop with a line number. No bug that breaks memory came up.
E5009 rejected two calls, at least one of them correct, and no mistake was found by it. So the experiment
shows a price of that rule and no gain. It does not show that there is none: programs
like these, without parallel use of the same data, are not where the rule helps most.

## Which detours does another kind of program need too?

Looked at: the samples in the appendices of the specification of v0.5.0 (games, an
order book and others) and the programs of
[chidoli-lang/bench](https://github.com/chidoli-lang/bench). They were searched with a
script for the marks of each detour, and read where it found one. So "none found" is
weaker than a full reading, and these programs were written inside the same limits.

| Detour | Elsewhere | Result |
| --- | --- | --- |
| A `let` with a name that nobody uses, for the value of a call | Appendix D (`insert`), H (`remove`, `set`), J (`put`); `maps` (`put`) | **Proposed** |
| An empty `None {}`, when only one case matters | Appendix C, D, H, K; `maps`, `spawn` | **Proposed** |
| A `Result` whose value has no meaning | Appendix K returns `Ok(0)` | Part of the first proposal |
| The literal of a pool struct once more in each caller | Appendix J, twice | Watch |
| Many parameters, since a struct cannot hold a reference or a slice | One function with six in Appendix K | Watch. It touches the rules for escapes, on which memory safety rests |
| A `let` before a call, for E5009 | Not counted | Watch |
| Numbered constants instead of a union, since `==` does not apply to one | None found; the samples use unions with `match` | Not proposed |
| Rows of different pools are all `i32` | None found; the samples use handles | Not proposed, though it caused a bug |
| No size of a type | None found | Not proposed |
| No `str` as a result, in an array or as a key; no list or map in a field; no function values | None found | Not proposed. A compiler needs them, a real-time program may not |

### Proposal 1: a call whose value is not needed

A way to say that the value of a call is dropped on purpose, and a `Result` without a
value for a function that can only fail. Today both need a name or a number without a
meaning, and a reader must find out that nobody uses it. An error must still not be
dropped silently.

### Proposal 2: a condition on one case

A way to ask for one case of an `Option`, `Result` or union, with its payload, without
a `match` that has an empty arm. `match` stays the form for all cases, so a new case is
still found by the compiler wherever all matter.

Both were left out of v0.0.3 or later versions until samples show a need. The table is
that evidence. The syntax is open.

## Is it fast enough?

`format` takes 38 ms and 35 MB for 2.4 MB of source, with starting and reading the file.
No detour was needed for speed. The capacities are bounds for the worst case, which
costs addresses and not memory. So nothing here speaks against a compiler in Chidoli.

## What this does not show

- One model did everything, authors, readers and this judgement. Each reader made one
  change.
- The task had an exact specification, 5,022 test files and an official program to compare
  with. Few programs have that. Without the comparison, both bugs of the layout would
  have stayed.
- Later authors read the logs of earlier steps, and knew E5009 from them.
- The formatter keeps no table of names beyond the imports and has no lists that grow.
  Type checking needs both, exactly where the table above says that the language has
  nothing direct.
- Lexer, parser and layout are about a tenth of the lines of the official compiler;
  checking alone is about half.

## Is a next step worth it?

**Yes, but later, and small.** The parts that are done were the easy ones for the
language, so more of the same would show little. Type checking and C output for a small
subset (functions, integers, `if`, `for`, structs) would show what is missing for a
compiler. Recommended order:

1. The two proposals go to the official repository, after v0.5.0. They help every
   program.
2. Then type checking and C output for the subset, with a new design and a new point to
   stop at.

Until then this repository rests. Making a compiler in Chidoli the official one is not
suggested by anything here, and stays a separate decision.
