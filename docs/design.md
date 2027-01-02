# Design of the first goal: the formatter

This goal is reached. It was done with v0.4.0; since 2026-12-31 the same programs are
built with v0.5.0 and pass the same comparisons with its tests, 5,415 files. No line of
`src/` had to change. With v0.6.0 the lexer and the parser read its new syntax too, and with v0.6.1 their tables became lists. The [second
goal](compiler.md) is a compiler.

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
| `format_main.chi` | The exported function: source and output as `[]u8`; gives a length or an error. `lex_main.chi` and `parse_main.chi` do the same for the parts, only for the tests |
| `lexer.chi` | Tokens, comments and line breaks (sections 2 and 31) |
| `parser.chi` | The tree and the syntax errors (section 3) |
| `output.chi` | Writing text, numbers and errors into bytes |
| `layout.chi` | The canonical layout (section 16) |

## Data

| Data | Choice | Reason |
| --- | --- | --- |
| Text | Every token has a start and a length in the source | A string cannot be stored in a struct |
| Tokens and comments | Lists: added at the end, never removed, read by row. Until v0.6.1 they were pools | Before v0.6.1 a pool could be a field of a struct, and a list could not |
| Tree | A list of nodes; children are rows of the list, `i32`. The source, the tokens and the comments are in the same struct since v0.6.1 | A type cannot contain itself. No node is removed, so a row stays right |
| Kinds of tokens and nodes | A distinct `u8` with constants | `==` does not apply to a union |
| Children of variable number | The first child, and in each child the next one | There is no list of lists |
| Names | Each token of a name has a class: what its spelling means to the grammar (upper case, `None`, a type with brackets, an imported module). Two passes before the parser find it, so the parser itself never reads the source | The grammar asks nothing else about a name |
| Imported modules | A table from a hash to the last import with it; imports with the same hash are linked, and bytes are compared. Two slices, only for the pass that needs them | A string cannot be a key of a map |
| State of the parser | A field of the tree, with the position | The tree is one parameter |
| Layout | One pass over tokens and comments. What it asks of the tree is first written down for each token, in a slice of five `bool`: begins a statement, begins an element, unary, `{` of a literal, bracket of a list over several lines | The pass itself then needs no tree walk beside it, only a stack of at most 256 open brackets |
| Lines and blanks | Not stored: every token and comment has its line in the source | A break is a difference of two lines, a blank line one of more than 1 |
| Errors | `Result` with a code and a position; the first error ends the run | The formatter reports only the first one |

**Memory.** Every capacity is fixed when it is made. A token and a comment
have at least one byte each, so the length of the source bounds both. Each node
owns a token that no other node owns (the comment at `node_capacity` in
`parser.chi`), so there are at most as many nodes as tokens, and never more than
1,000,000. For a file of 4 MiB the block has 162 MB (168 MB for `parse`). Whether
these bounds waste too much memory is one of the things to measure.

**Output.** It can be far longer than the source: a line inside of 255 blocks has
1,020 spaces before it. But a layout over 4 MiB is an error when the source is not
(16.3). So the room for the output is always 4 MiB, and the layout ends at the first
piece that does not fit.

**Stack.** The parser calls itself only for a bracket (at most 256 are open) and
for an operator of a higher precedence (ten). Everything that can be longer is a
loop: operators of one precedence, `.a` and `[i]`, `[]` and `soa` before a type,
`else if`, and runs of `not`, `-` and `~`. Writing the tree follows the links
between the nodes and needs no stack, and the layout does not call itself.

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
   parentheses. The official compiler must generate the same C for it as for the
   original file, but for the columns ([tree.md](tree.md#parentheses)). The test
   files hardly mix operators, so random mixtures of all of them are compared too.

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
