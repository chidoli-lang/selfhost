# Step 2: parser

2026-12-30, compiler v0.4.0 (`99c7feba`), Claude Opus 5.6. The program is
[`src/parser.chi`](../src/parser.chi), with
[`src/parse_main.chi`](../src/parse_main.chi) and
[`src/parse.c`](../src/parse.c). The functions that write text moved from
`lex_main.chi` to [`src/output.chi`](../src/output.chi), and a token got one more
field.

## Counts

- 1,452 lines of Chidoli in `parser.chi`, 323 in `parse_main.chi`, 46 in
  `output.chi`; 100 lines of C. The three functions that write the kinds of nodes
  were first written out by a throwaway script from the list of kinds.
- Before the first run, the author had read sections 2, 3, 16, 17, 20, 23, 24.1,
  24.2, 26.2, 29, 31 and 35, and parts of 4 to 13 and 15, besides the quick
  reference, the probe and the lexer.
- Also before it, about 480 short pieces of wrong and right code went through
  `chidoli fmt --check`, to see whether the author read section 3 as the official
  compiler does. All results were as expected from the rules. So the first
  comparison below is not that of a parser written from the text alone.

Runs of the compiler (`check` or `build`) on this code:

| Run | Command | Result |
| --- | --- | --- |
| 1 | `check src/lex_main.chi` (`lexer.chi` changed, `output.chi` new) | Accepted |
| 2 | `check src/parse_main.chi` (new, with `parser.chi`, new) | Accepted |
| 3 to 6 | `build.sh`: `check --c-header` and `build --library` for both programs | Accepted |
| 7 to 18 | `build.sh` three times: comments of `parser.chi` for the layout, then only C changed | Accepted |
| 19 to 22 | `build.sh` after the bug in `parse_defer` was fixed | Accepted |
| 23 to 30 | `build.sh` twice: the last state, then a number in a comment changed | Accepted |

- Every new file was accepted at its first run. No error code at all.
- Five parsers with a wrong precedence, made on purpose to test the tests, were
  built once each and accepted too. They are not in the table.
- `parser.chi` did not have the canonical layout at first: a heading in a comment
  with an empty line after it, eight times. The formatter takes such a line out.
  The other new files had it at once.
- `parse.c` compiled at the first try.

Comparison of errors with `chidoli fmt --check` (`test/parse.sh`: every `.chi`
file in `.tools/tests`, every `.in` file in `.tools/tests/16`):

| Run | Files | The same error | Accepted by both | Differ |
| --- | --- | --- | --- | --- |
| First complete one, before any fix | 5,022 | 389 | 4,633 | 0 |
| Last one | 5,022 | 389 | 4,633 | 0 |

Comparison of trees by the generated C (`test/parens.sh`: every program in
`.tools/tests`):

| Run | Programs | Do not build | Same C | Not compared | Differ |
| --- | --- | --- | --- | --- | --- |
| First complete one, before any fix | 4,760 | 2,968 | 1,685 | 0 | 107 |
| Last one | 4,760 | 2,968 | 1,785 | 7 | 0 |

- All 107 were faults of the script, none of the parser: 100 had a column in a
  form that the script did not blank. The other 7 have more than 256 open
  brackets once the parentheses are in, so the official compiler refuses them
  (E9001). They are listed by the script as not compared: `unary_limit_accepted`
  (3), `stop_r0401_nested_not` and `stop_r0401_nested_operands` (11), and
  `limit_body_tokens_` `field_exact_valid`, `mixed_exact_valid`,
  `same_list_exact_valid` and `soa_len_valid` (24).
- Of the 1,785, 733 have no unary or binary operator in the main file, so they
  show little.
- The programs that do not build are tests of errors.

**The test files are a weak check of precedence.** Five wrong parsers were given
to `parens.sh`. Found: operators of one precedence from the right (32 programs
differ), `not` tighter than a comparison (1), `or` and `and` at one precedence (1).
Not found: `|` at the precedence of `&`, and `<<` at the precedence of `+`. So
`test/parens_edge.sh` was added: random mixtures of all operators. It finds all
five. The first run in which all its programs could be compared had no difference
that came from the parser; before, 61 of 100 differed because the official
compiler breaks a line of C after 4,000 characters, the digits of the columns
included.

`test/parse_edge.sh` adds the limits of 12.6, chains of up to 1,000,000 tokens, 256
brackets in each other, one program cut after each of its bytes, test files with
random changes, and random pieces of code:

| Run | Files | Differ |
| --- | --- | --- |
| First, without random files | 580 | 0 |
| With 3,000 changed files (seed 1) | 3,579 | 0 |
| With 3,000 changed files and 3,000 of random pieces (seed 2) | 6,579 | 0 |
| With 4,000 of each (seeds 3, 4 and 5), after the bug below was fixed | 3 times 8,582 | 0 |
| With 1,000 of each (seed 6), last state | 2,582 | 0 |

What is not compared with the official compiler: the kinds, names and marks of
nodes other than `binary` and `unary`, and their places. They are checked only by
`test/tree_items.awk`, which the same author wrote from the same description: the
children of each kind, places inside the parent and in order, each node from a
token to a token of `out/lex`, and no token outside of a declaration. It was given
an empty and 14 wrong outputs and rejected each. No check reads the texts of nodes.

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| `NodeKind`: a distinct `u8` and 51 numbered constants | `==` does not apply to a union, and a `match` needs an arm for every case. With payloads it would be larger too, and every reader would need a `match` | A union, with `==` for one without payloads |
| `write_declaration_kind` and two more: `write_text` in 51 branches | A function cannot return a `str`, and an array cannot hold one | `fn text_of(kind: NodeKind) -> str` |
| Children, parents and names are `i32` rows with `nothing` = -1 | `get` with a handle gives an `Option`, so each step in the tree would be a `match`, for nodes that are never removed. The type does not tell a row of a node from one of a token | A handle that is right by construction, for a pool without `remove` |
| 26 times `let made = parse_x(tokens, mut tree)?` before `link(mut tree, mut list, made)` | E5009; known from the steps before, so it cost no run | `link(mut tree, mut list, parse_x(tokens, mut tree)?)` |
| 35 local `let` whose name nobody uses: `let close = leave(...)?`, `let line = expect(...)?` | A `Result` cannot be dropped, and `?` gives a value that a statement cannot be | `expect(tokens, mut tree, lexer.kind_colon)?` as a statement |
| `parse_list` gives a count, and `insert` a handle, that nobody needs | The same: a function that can only fail needs a dummy value | A `Result` without a value |
| `Children`, a struct of two rows, instead of a list of nodes | A list cannot be a field or be returned, and one list for each call would need its own arena | A growing list for each call |
| `Element`, a union with an arm for each sort of list element | No function values: one `parse_list` for five sorts of elements needs a `match` inside | A function as a parameter |
| `class` in the token of the lexer, filled by the parser | The names must be compared with the source and with the imports. This could be a parameter of most functions, or a map; a map may not be a field | The source or a map in the state of the parser |
| `find_modules`: a hash table of two slices | A string cannot be a key of a map | `Map[str, …]` |
| A literal of `Tree` in the caller; `node_capacity`, `pool_bytes` with the sizes 28 and 12 as numbers | As in step 1: a pool struct cannot be returned, no expression gives the size of a type | `fn new_tree(a: mut Arena, length: i64) -> Tree` |
| `tokens: ref …, tree: mut Tree` in nearly all functions, and `mut tree` in 239 places | A struct cannot hold a reference | A struct for the parser with a reference to the tokens |
| `match operand` with an empty arm in `parse_defer` | No test for one case as a condition | `if operand is Err(fault) and fault.code == 2002` |
| Loops with `hang` and `settle` for `else if` and types; runs of `not` at once | Not the language: a call for each level would be too deep for any fixed stack | |

## Errors for code that was right

None.

## Bugs

- In the Chidoli code, one is known: after `defer g(a + a + …).x` the parser read
  the call a second time, to find out which error it is, and made its nodes a
  second time. There is room for one time only, so it stopped with R0506 (insert
  into a full pool), and `parse` ended with exit code 3. Found by the author's own
  reading, when comparing the proof of the bound for nodes with the code; 9,000
  random files had not shown it. The stop named the line. Now no token is read
  into nodes twice, and `parse_edge.sh` has three inputs for it.
- In the tests:
  - `parens.sh`: the two faults above (forms of columns, breaks after 4,000
    characters). Found by its own differences.
  - `parse_edge.sh`: `--` is an error of the lexer (E1003), so the inputs for the
    limit of unary `-` did not test it; one input was over 4 MiB. Both agreed with
    the official compiler, so no difference showed it. Found by looking at each
    result.
  - `parens_edge.sh` first made programs that do not build (a line break in a
    list, `--`, a signed shift amount, a literal beside a `u64`). Four runs until
    all built. The script fails if one does not.
  - `tree_items.awk` accepted an empty output for any file. Found by giving it wrong
    ones. The check with the tokens of `out/lex` was added for it; its first run
    reported 4,384 files, because `awk` takes a variable without a value as the
    index `""` and not `0`.

Looked up in the specification because the quick reference was not enough: that no
local may have the name of anything at top level (4.4), the sizes of structs
(5.5), what a stack frame costs (11.3) and how much of the stack a library uses
(35.6), pool structs as parameters (10.10), how constants of distinct types are
given (8.7, 8.8), what other modules see (23.6), and all of section 3 with its
errors, for which the reference is not made.

No rule or message misled the author. The hardest part was which error comes at
which token: the general rule (E2001 at the first token that the grammar does not
allow) has many exceptions, in 3.2, 3.4, 3.10, 3.11, 3.13, 3.14 and 3.20, and they
meet at the same token. `defer` is the hardest: a method call later in the line
changes the error.

## Doubt about the official compiler

23.3 counts more than 1,024 modules as an error of phase 3 "of the file with that
import", and 16.3 says that `fmt` accepts only files without an error of phases 1
to 3. `chidoli fmt --check` accepts a file with 1,025 different imports. `parse`
accepts it too, because it sees one file and not the program; this follows the
compiler, not the words of 16.3. No other difference between the compiler and the
specification was found.

One more place where two rules meet was found later, by a wrong expectation: for
`for {} else {}`, 3.3 can be read as E2003 (`else` after any other statement) and
3.10 (case 5) as E2006 (something after the closing `}`). At a shared place 13.3
takes the lower code, but the official compiler reports E2006, and so does `parse`.

## Hard to read

An agent (the same model) that had not seen the code got one change to make: a
statement `loop` with a new keyword, default values of parameters, and a binary
operator `else` that is looser than `or` and associates to the right.

- Accepted at the second run of the compiler. The first gave E5009: `tree` as a
  `mut` argument and read in another argument of the same call. The help named the
  fix. The layout was canonical at once.
- 33 inputs that it did not know: all right. Two expected outputs written for them
  were wrong, not the parser. On the test files only `reserved_loop.chi` changed, as
  it should, and 400,000 of the new operators in a row do not overflow the stack.
- It took 16 minutes, most of them for its own tests. The change of the lexer step
  took one minute, but was much smaller.
- It named as easy: all rules for blocks came with one line in `starts_statement` and
  one branch in `parse_statement`; the rules for headers, brackets and targets held
  for the new forms without a change.
- It named as easy to get wrong:
  - The kinds are numbers, and ranges of them have a meaning, as in step 1. The new
    keyword moved all later constants, which is most of the change in the lexer. For
    nodes, only `write_node` in another file shows what the ranges mean.
  - The last branch of the functions that write a kind takes every unknown kind: a
    forgotten `loop` would be written as `return`, without a compile error. A union
    and `match` would find it.
  - Parameters are parsed in `parse_element`, not beside `parse_signature`.
  - An operator that associates to the right must be a loop with `hang` and `settle`:
    in `precedence` it would be wrong, and as a call it would overflow the stack.

## A second check of the tree

The gap named above, kinds, texts and places of all nodes, was closed by a program
that the author of the parser did not see. It was written from the specification and
`docs/tree.md` only, and is not in this repository.

- It makes random programs with all forms of declarations, types, statements and
  expressions, together with their tree. The official compiler accepts all of them.
  The tree and the output with parentheses were equal for all of 20,000 programs.
- It changes one or two tokens in test files and in its own programs. For 32,000
  such files, 27,594 of them with an error, code, line and column were those of the
  official compiler.

## Speed and memory

Apple M5, macOS, 61 runs of each with `src/parser.chi` 45 times in one file, its import
once: 2,364,133 bytes, 491,222 tokens, 260,056 nodes. The times are those of the whole
program, with starting, reading the file and making the text (7.2 MB for the tree).
**The machine was busy with other work**, so the smallest time says more than the
median.

| Program | Min | Median | Processor time, median | Peak memory |
| --- | --- | --- | --- | --- |
| `lex` | 26.5 ms | 34.1 ms | 31.0 ms | 26.8 MB |
| `parse` | 42.9 ms | 53.8 ms | 51.0 ms | 37.1 MB |
| `parse --parens` | 33.6 ms | 41.9 ms | 39.9 ms | 36.6 MB |
| `parse`, empty file | 2.7 ms | 3.8 ms | 2.1 ms | 1.8 MB |

So the bounds of the capacities (168 MB for a file of 4 MiB) cost addresses, not
memory: pages that are never touched do not count.

The stack was measured, since it had to be chosen: the deepest file known (256 calls
in each other, with all ten precedences before each) needs between 20 and 21 MiB as the
`stack` of the start function. `parse.c` runs the library on a thread with 32 MiB. If
a file needed more, the library would stop with R0401 and not overflow.
