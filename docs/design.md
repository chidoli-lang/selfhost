# Design of the first goal: the formatter

The first goal is a formatter written in Chidoli whose output equals that of
`chidoli fmt` byte for byte. It needs a lexer, a parser and the canonical
layout, and it has an exact answer to compare with. After it the experiment
stops and is judged.

## Fixed points

| Point | Choice |
| --- | --- |
| Language and compiler | v0.4.0, at commit `99c7feba` of [chidoli-lang/chidoli](https://github.com/chidoli-lang/chidoli). A later version is taken only between two steps |
| Who writes | AI agents only |
| What the writing agent may read | The [specification of v0.4.0](https://github.com/chidoli-lang/chidoli/tree/99c7feba/spec/v0.4.0), its quick reference, the test files, this repository and the messages of the compiler |
| What it may not read | The source of the official compiler and of the reference interpreter. A translation would not show whether a program can be designed in Chidoli |
| Languages here | Chidoli; C for files and arguments; shell for the comparison |

## Shape of the program

Chidoli has no access to files or arguments of its own. So the formatter is a
library (section 35 of the specification), and a small C program around it
reads the file, calls it once and writes the result:

```text
source bytes -> lexer -> tokens, comments -> parser -> tree -> layout -> bytes
```

| Module | Contents |
| --- | --- |
| `main.chi` | The exported function: source and output as `[]u8`; gives a length or an error |
| `lexer.chi` | Tokens, comments and line breaks (sections 2 and 31) |
| `names.chi` | A number for each different identifier |
| `parser.chi` | The tree and the syntax errors (section 3) |
| `layout.chi` | The canonical layout (section 16) |

## Data

| Data | Choice | Reason |
| --- | --- | --- |
| Text | Every token has a start and a length in the source | A string cannot be stored in a struct |
| Tokens and comments | Pools used as growing arrays: added at the end, never removed, read by row | A pool may be a field of a struct, a list may not |
| Tree | A pool of nodes; the kind is a union, children are handles | A type cannot contain itself |
| Children of variable number | The first child, and in each child the next one | There is no list of lists |
| Names | A map from a 32-bit hash to the newest name with it; names with the same hash are linked, and bytes are compared | A string cannot be a key of a map |
| State of the parser | One struct with the pools and the position. The map is a parameter of its own | A map may not be a field |
| Errors | `Result` with a code and a position; the first error ends the run | The formatter reports only the first one |

**Memory.** Every capacity is fixed when it is made. A token and a comment
have at least one byte each, so the length of the source bounds both. The bound
for nodes is to be shown with the parser. Whether these bounds waste too much
memory for a file of 4 MiB is one of the things to measure.

**Probe.** [`probe/`](probe/) is a small program with these choices: names, a
recursive parser with a tree, and a call from C. It works with v0.4.0. It
covers neither large inputs nor speed.

## Comparison with the official formatter

The input is every `.chi` file below `tests/v0.4.0/` and every `.in` file below
`tests/v0.4.0/16/` at the fixed commit. The official formatter runs on a copy.

1. **Accepted files:** the output is equal byte for byte, and formatting it
   again changes nothing.
2. **Rejected files:** the code, line and column of the error are equal. The
   words of the message are not compared.
3. **The tree:** the layout hardly depends on precedence, so equal output does
   not prove the tree. A second output writes every expression with all its
   parentheses. It is compared with cases derived from rule 3.8.

Not part of the goal: replacing the file in place, its permissions and access
control lists, and `--check` (16.4).

A file that differs is never taken off the list silently. The number of files
compared and of those that differ is recorded.

## Steps

Each step is one or a few pull requests and ends with its record.

1. Lexer, with a program that writes the tokens.
2. Parser, with the output of the tree.
3. Layout, and the comparison with the official formatter.
4. A judgement of the experiment.

## What is recorded

One file for each step in [`log/`](../log/README.md). The aim is to count, so
that "hard to write" is more than an impression.

| Question | Measure |
| --- | --- |
| Is it easy to write? | Runs of the compiler until a new piece of code is accepted; the error codes on the way |
| Is it easy to read? | An agent that has not seen the work gets a small change to make. Is it right, and after how many tries? |
| Is it correct? | Files that differ from the official formatter, with the cause of each |
| Do the safety rules help? | Bugs found by a compile error or a stop, and errors for code that was right |
| What is missing? | Each detour: where, why, and what the direct form would be |
| Is it fast? | Bytes per second and peak memory of each step |

## The judgement after step 3

- Were the difficulties those of the language, of its messages, or of the task?
- Which detours would another kind of program need too? Only these become
  proposals for the language. Chidoli is made for real-time processing, and a
  compiler alone is no reason to change it.
- Is a next step worth it: type checking and C output for a small subset?

Making this the official compiler is a separate, later decision. It would also
need an answer to these questions:

- How is the first compiler built without an older one: is the compiler in Go
  kept, or generated C stored?
- What must hold before the change: equal results on all tests, the limits on
  compile time, a language that changes seldom?
