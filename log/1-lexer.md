# Step 1: lexer

2026-12-30, compiler v0.4.0 (`99c7feba`), Claude Opus 5.6. The program is
[`src/lexer.chi`](../src/lexer.chi), with
[`src/lex_main.chi`](../src/lex_main.chi) and [`src/lex.c`](../src/lex.c).

## Counts

- 1,013 lines of Chidoli in `lexer.chi`, 126 in `lex_main.chi`; 65 lines of C.
  The tables in `lexer.chi` (kinds, words, symbols) were first written out by a
  throwaway script from the lists in 2.4, 2.5, 2.9 and 2.10.
- Before the first run, the author had read sections 2, 16, 20, 29.1, 31 and 35,
  most of 13.1 to 13.3, 12.6, and parts of 4, 5, 6, 7, 10, 11 and 23, besides the
  quick reference and the probe.

Runs of the compiler (`check` or `build`) on this code:

| Run | Command | Result |
| --- | --- | --- |
| 1 | `check --c-header` | Rejected: E1009 in `lexer.chi` |
| 2 | `check --c-header` | Accepted |
| 3, 4 | `check --c-header`, `build --library` in `build.sh` | Accepted |
| 5, 6 | The same, after a line was broken and a comment removed | Accepted |

- `lexer.chi` was not accepted at its first run, but at the second.
- `lex_main.chi` had no error of its own, but run 1 says only that it has none of
  phases 1 to 3: the error in `lexer.chi` ended the run. It was accepted
  unchanged at run 2.
- Errors: E1009 once. No type, flow or exclusivity error.
- Both files had the canonical layout at the first `fmt --check` that got as far
  as the layout.
- `lex.c` compiled at the first try.

Comparison with `chidoli fmt --check` (`test/lex.sh`: every `.chi` file in
`.tools/tests`, every `.in` file in `.tools/tests/16`):

| Run | Files | With a lexical error | Without | Differ |
| --- | --- | --- | --- | --- |
| First complete one, before any fix | 5,022 | 116 | 4,906 | 0 |
| Last one | 5,022 | 116 | 4,906 | 0 |

Of the 4,906, 266 have an error of the parser and 7 a limit of the parser (E9001
for unary operators, parameters and type parameters), told apart by the words of
the message; `lex.sh` lists these 7.

What this shows: the official compiler has no output of tokens, so only errors
are compared with it. The kinds and places of tokens are checked by
`test/lex_items.awk`, which the same author wrote from the same rules. Eight
wrong outputs and an empty one were given to it, and it rejected each.

`test/lex_edge.sh` adds 25 inputs, most at the limits of 12.6, and random lines.
Its first run (4,024 files) reported 1 difference, which was an error of the
test; see below. After that: 0 differences in 125, three times 2,025, and 3,025
files (seeds 1 to 5).

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| `Kind`: a distinct `u8` and 78 numbered constants | `==` does not apply to a union, and a `match` needs an arm for every case | A union, with `==` for one without payloads |
| `word_kind`: a chain of `if`, by length, for 45 words | An array cannot hold strings, and a string cannot be a key of a map or a global constant | A constant table of words and kinds |
| `write_kind`: `write_text` in every branch | A function cannot return a `str` | `fn text_of(kind: Kind) -> str` |
| `token_capacity`, `comment_capacity`, and a literal of `Tokens` in the caller | Only an opening function for C may return a pool struct | `fn new_tokens(a: mut Arena, length: i64) -> Tokens` |
| `pool_bytes` has the sizes 16 and 12 of the structs and 12 of a slot as numbers | No expression gives the size of a type | A size of a type, or of a pool with a capacity |
| Tokens and comments in pools, as `docs/design.md` says | A list cannot be a field. Each element takes 12 more bytes for a slot, and each `insert` needs a `let` for a handle that nobody uses | A list as a field |
| `s.fault` is looked at with `match` and an empty arm, 5 times | No test for `None` as a condition | `if s.fault == None {` |
| `exceed` sets a flag that the loop reads | `?` needs a value: a function that can only fail would give a `Result` with a dummy, and could not be called as a statement | A `Result` without a value |
| `let start = s.at` before `report(mut s, code, start)` | E5009; known from the step before, so it cost no run | `report(mut s, code, s.at)` |
| `carriage_return: u8 = 13` | A byte literal has no escape for it | `'\r'` |
| `lex.c` starts the library twice | The size of the work block is computed in Chidoli, which runs only after a start. The first start has no memory | The choice of this program: a constant in C would do too |

## Errors for code that was right

None. The E1009 was a mistake: 31.1 says that `\r` is no escape, and the author
had read it.

## Bugs

- In the Chidoli code: `'\r'`, found by the compiler (E1009). No other is known.
  No stop at run time was seen.
- In the tests:
  - `lex.sh` guessed the words of two messages of E9001 (file size, tokens), so
    it took the limit of the size for one of the parser. Found by the comparison
    of `size_over.chi`; the lexer was right.
  - Five inputs of `lex_edge.sh` were empty or cut short, since `awk` takes no LF
    in a variable. Found by its messages.
  - The first `lex_items.awk` kept the whole file in one string and took too long
    for files of up to 4 MiB; the run was stopped and it was rewritten to go line
    by line.

Looked up in the specification because the quick reference was not enough: that
`==` does not apply to unions (6.4) but does to distinct types (5.15), what a
constant expression may have (6.9), what other modules see (23.4 to 23.6), how
much memory a pool takes (10.10), the sizes of structs (5.5), how C starts a
library and what a start without memory means (35.6), and the forms of valid
UTF-8 (5.12). The escapes of a byte literal are in the reference only as `'\n'`,
without a word that `'\r'` is none.

No rule or message misled the author. The message of the one error named the
allowed escapes.

## Hard to read

An agent (the same model) that had not seen the code got one change to make: a
keyword, two operators, two escapes in byte literals and a new kind of token.
It could read the code, `docs/tokens.md` and the specification.

- Accepted at the first run of the compiler, with canonical layout.
- 28 inputs that it did not know: all right. On the test files, only the one
  about the new escape `\0` changed, as it should.
- It named as easy: short functions, clear names, comments with the number of
  the rule. It did not open the specification.
- It named as easy to get wrong:
  - The kinds are numbers, and ranges of them have a meaning. A new keyword or
    operand must stand inside its range, so all later constants were numbered
    again; that is most of its change. A kind added at the end would be written
    as `op`, and it expects no error from the compiler. This follows from the
    first detour above.
  - One new kind of token touches four or five places in two files, and nothing
    links them.
  - The limit of 255 is checked in each scanner by itself.
  - The escapes of strings and of byte literals are in two unrelated places.

One change by one agent is a small sample.

## A second lexer

Another lexer, written independently from the same rules and the same
description of the output, gave the same output for all 5,022 test files
(691,350 items) and for 12,000 random files. So the kinds of the tokens, which
the official compiler does not show, have a check that this author did not
write.

## Speed and memory

Apple M5, macOS, 31 runs of `out/lex` with `src/lexer.chi` 100 times in one file:
2,838,700 bytes, 644,200 items. The times are those of the whole program, with
starting, reading the file and making the text.

| Input | Median | Min | Max | Peak memory |
| --- | --- | --- | --- | --- |
| 2.8 MB | 27.8 ms | 27.3 ms | 32.8 ms | 31.7 MB |
| Empty file | 1.7 ms | 1.5 ms | 2.5 ms | 1.8 MB |

That is about 100 MB of source per second. The machine was in normal use.
