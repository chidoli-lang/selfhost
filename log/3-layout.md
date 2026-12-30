# Step 3: layout

2026-12-30, compiler v0.4.0 (`99c7feba`), Claude Opus 5.6. The program is
[`src/layout.chi`](../src/layout.chi), with
[`src/format_main.chi`](../src/format_main.chi) and
[`src/format.c`](../src/format.c). In the lexer, two constants became `pub`; the
parser did not change.

## Counts

- 430 lines of Chidoli in `layout.chi`, 55 in `format_main.chi`; 98 lines of C, most
  of them those of `parse.c` with other names.
- Before the first run, the author had read sections 2, 3, 12.6, 13.3 and 16, the quick
  reference, `docs/`, the lexer, the parser and the logs before, but not 29.1 and 35:
  the marks and the calls from C were known from the code. Also 27 of the 34 pairs of
  input and output in the tests of section 16, so the first comparison is not that of a
  program written from the text alone.

Runs of the compiler (`check` or `build`) on this code:

| Run | Command | Result |
| --- | --- | --- |
| 1 | `check src/format_main.chi` (new, with `layout.chi`, new, and `lexer.chi`, changed) | Rejected: E5009 in `layout.chi` |
| 2 | The same, after a `let` was added | Accepted |
| 3 to 8 | `build.sh`: `check --c-header` and `build --library` for the three programs | Accepted |
| 9 to 14 | `build.sh` after the first bug was fixed | Accepted |
| 15 to 20 | `build.sh` after the second bug was fixed | Accepted |
| 21 to 26 | `build.sh` for the last runs of the tests, nothing changed | Accepted |

- `layout.chi` was not accepted at its first run, but at the second. `format_main.chi`
  had no error of its own, and was accepted unchanged at run 2.
- Errors: E5009 once. No type or flow error.
- All files had the canonical layout at the first `fmt --check`, and `out/format`
  agrees.
- `format.c` compiled at the first try.
- 19 wrong layouts, made on purpose to test the tests, were built once each and
  accepted too. They are not in the table.

Comparison with `chidoli fmt` (`test/format.sh`: every `.chi` file in `.tools/tests`,
every `.in` file in `.tools/tests/16`). Equal means: the same bytes, and the same
again when the output is formatted once more; or the same code, line and column of
the error.

| Run | Files | Canonical before | Changed | The same error | Differ |
| --- | --- | --- | --- | --- | --- |
| First complete one, before any fix | 5,022 | 2,686 | 24 | 389 | 1,923 |
| After the first bug | 5,022 | 4,594 | 39 | 389 | 0 |
| Last one | 5,022 | 4,594 | 39 | 389 | 0 |

All 1,923 had one cause, the first bug below. Only 39 files are not canonical, so this
comparison says little about most rules.

`test/format_edge.sh` makes inputs that are not canonical: test files with a random
layout, one program with all forms and a comment or blank lines at each place in turn,
the limits of 12.6 and 16.3, very long and very deep files:

| Run | Files | Accepted and changed | Differ |
| --- | --- | --- | --- |
| First complete one (3,000 random files, seed 1), before any fix | 4,163 | 3,066 | 44 |
| The same, after the second bug was fixed | 4,163 | 3,110 | 0 |
| The same, after more places were tried | 5,716 | 4,033 | 0 |
| 3,000 random files, seed 2, after its inputs were repaired | 5,716 | 4,790 | 0 |
| 4,000 random files, seeds 3 and 4 | 2 times 6,716 | 6,244 and 6,269 | 0 |
| Last ones: 4,000 random files, seeds 5 and 6, after the wrong layouts below | 2 times 6,900 | 6,413 and 6,427 | 0 |

All 44 had one cause, the second bug below. The rest of the files are errors, equal
from both.

`COMPARE=test/format.sh test/parse_edge.sh`, with the limits and wrong programs of step
2: 4,582 files (2,000 of each random sort, seed 11), 0 differ at its only run. The tests
of the lexer and the parser were run again: `lex.sh` and `parse.sh` 5,022 files each,
`lex_edge.sh` with 1,000 random files, `parse_edge.sh` 4,582 files: 0 differ.

**Can the tests fail?** 19 wrong layouts were given to them, each with one condition
changed or left out. The 17 of the first round went to both scripts (`format_edge.sh`
with 400 random files):

- `format.sh` found 12 of the 17, six of them by one or three files only.
- `format_edge.sh` found 14. Of the other three, one was no fault at all (a limit
  changed for a piece that is never the last one). The other two were real gaps: no
  input had `-~a`, and none a `.` after a float (`1.5 .a`). Both forms are now in the
  program with all forms, and both wrong layouts are found.
- Two more, with the limit of 4 MiB wrong by one byte in each direction, are found by
  `format_edge.sh`.

## Experiments with the official formatter

One, before writing: a file of 27 lines. It was to show how a line is indented that
continues the condition of an `else if`, when that line does not begin with the `else
if` (see the doubt below). It also had a start line, comments and blank lines between
global `let`s, and an empty body over two lines before `else`; these came out as
expected. While writing there was none.

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| `row == tree.nodes.rows[s.next].first`: rows of tokens and rows of nodes are both `i32` | A choice of step 2. A distinct type for each is possible, but then every index needs a conversion, `rows[i32(row)]`. The first bug came from it | An index of a distinct type, bound to one pool or slice |
| `s.next != parser.nothing and …`, `s.last != parser.nothing` | The same choice: -1 for no row. An `Option` would need a `match` with an empty arm | A test for `None` as a condition |
| `s.full`, a flag that each writing function looks at and the loop reads | A function that can only fail needs a dummy value, and cannot be called as a statement with `?` | A `Result` without a value |
| `let indent = s.indent` before `begin_line(token.line, indent, mut out, mut s)` | E5009, the error of run 1 | `begin_line(token.line, s.indent, mut out, mut s)` |
| `source, found, tree, marks, row, out, s` as parameters: seven in `write_token` | A struct cannot hold a reference or a slice | A struct with the references |
| `mark_bytes` with the size 5 of `Mark` as a number | As in the steps before: no expression gives the size of a type | A size of a type |
| `let count = …?` and `let nodes = …?` in `format_main.chi`, which nobody uses | As in step 2 | `lexer.scan(source, mut found)?` as a statement |
| The literals of `Tokens` and `Tree` a third time, in `format_main.chi` | A pool struct cannot be returned | `fn new_tree(a: mut Arena, length: i64) -> Tree` |

What was direct: the stack of open brackets is an array in a struct, with the number
of brackets from another module as its length. The pass over tokens and comments needed
no other data structure.

## Errors for code that was right

One, E5009: `s.indent` is an `i32`, copied before the call, so nothing could go wrong.
The rule is in the quick reference, and the author knew it from the logs, but wrote the
call without thinking of it. The help named the fix.

## Bugs

In the Chidoli code, two. No stop at run time was seen, and no compile error found a
bug.

1. `row == s.next` compared the row of a token with the row of a node, both `i32`. So
   the blank line between two declarations was put at a wrong token. Found by the first
   run of `format.sh`. The detour table of step 2 names this danger: "The type does not
   tell a row of a node from one of a token".
2. The `]` of a slice type `[]T`, with a line break or a comment inside of its brackets,
   was indented like the closing bracket of a list. It continues a line, so it needs one
   step more. The author had concluded that only the closing bracket of a list or a body
   can begin a line, and forgot that no terminator follows `[`. Found by
   `format_edge.sh`; no test file has this.

In the tests:

- `format_edge.sh` first made many inputs that tested nothing: the `awk` of macOS takes
  an LF for a separator too when `split` gets a single character, so most of the
  comments came without their line end and hid the rest of the line. And the deep lists
  were errors, because of a line break before a `,`. The comparison was equal all the
  time. Found by looking at which inputs are errors, and why.
- `parse_edge.sh` of step 2 had the same fault with `split`: its random pieces with a
  line break had been cut into pieces without one. Repaired; no difference came up.

Looked up in the specification because the quick reference was not enough: only the rules
of the task (16, 2.12, 3.10, 3.11, 12.6). The quick reference and the code of the steps
before were enough for the language.

No rule or message misled the author. The hardest part was to find out what "the line
that starts the innermost statement" is when several constructs share lines.

## Doubts about the specification

16.2 indents a continuation line by 4 more spaces than "the line that starts the
innermost statement" it belongs to. In the grammar, what follows `else` in `else if` is
an `if_stmt` of its own. Here it starts on a line that itself continues another one:

```text
fn f() {
    if a +
        b {} else if c +
        d {}
}
```

Read with the grammar, `d` belongs to the statement that starts on the line with `b`, so
it would have 12 spaces. The official formatter gives it 8, as if the whole chain were
one statement. `format` does the same. The rule can be read both ways; a sentence on
`else if` would settle it. No difference between the official formatter and the
specification was found otherwise.

## A second check

A program that the author did not see, and that is not in this repository, made 15,000
files: random programs with all forms of the grammar, and test files, most of them with
random changes of spaces, line breaks, comments and final commas. `chidoli fmt` changed
8,856 of them, and 4,927 have an error. The output or the error was equal for all, and
formatting the output again changed nothing. The same check finds a program that only
copies its input in 269 of 300 files.

The author once read outside of what the task allowed: a pattern for file names was too
wide and showed results of earlier test runs. No code of the official compiler was in
them.

## Hard to read

An agent (the same model) that had not seen the code got one change to make: lists on
lines wider than 100 bytes are broken, and comments at the end of consecutive lines are
aligned.

- Accepted at the second run of the compiler. The first gave E4001 (an `i32` compared
  with an `i64`) and E3001 (it took `max` for a built-in function). Both messages were
  enough. No error about ownership or exclusive access.
- 33 inputs that it did not know: all right. One expected output written for them was
  wrong, not the formatter. Of the 5,022 test files, the 4,965 that have no wide line
  gave the expected bytes or error.
- It took 24 minutes, most of them for its own tests: 182 lines added in `layout.chi`,
  12 removed. It found no wrong output of its own code.
- It named as easy: the comments at the fields of `State` and `Mark`; `needs_space`,
  which depends on two tokens only and could be used again for the width; `mark_lists`,
  which shows how a list is found.
- It named as easy to get wrong:
  - `write_token`: the order in which `indent`, `base`, `open` and `level` change
    matters, and `joined`, `split` and `breaks` depend on each other.
  - The size of `Mark` is the number 5 in `mark_bytes`. A new field needs a change there,
    and forgetting it shows only as a stop.
  - A slice cannot be a field of a struct, so a new one became one more parameter of
    `write_token` and `write_comments`.
  - Rows are `i32` in some places and `i64` in others, with many conversions.
- The code and the documents did not say whether the function of a call is a node of its
  own below the call, which `is_element` depends on.

## Speed and memory

Apple M5, macOS, 61 runs of each with `src/parser.chi` 45 times in one file, its import
once: 2,364,133 bytes, 491,222 tokens. The times are those of the whole program, with
starting, reading the file and writing the output to nowhere. The machine did other work
too, but less than for step 2, so the numbers of `lex` and `parse` are lower than there.

| Program | Min | Median | Processor time, median | Peak memory |
| --- | --- | --- | --- | --- |
| `format` | 35.3 ms | 38.0 ms | 36.3 ms | 34.9 MB |
| `parse`, for comparison | 38.0 ms | 40.5 ms | 38.9 ms | 37.1 MB |
| `lex`, for comparison | 24.2 ms | 25.9 ms | 24.4 ms | 26.8 MB |
| `format`, empty file | 2.0 ms | 3.6 ms | 2.0 ms | 1.8 MB |

`parse` takes longer because it writes 7.2 MB of text, `format` 2.4 MB.
