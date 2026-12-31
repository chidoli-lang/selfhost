# Step 5: first programs

2026-12-31, compiler v0.5.0 (`19c06c25`), Claude Opus 5.6. The program is
[`src/compile_main.chi`](../src/compile_main.chi) with ten new modules, and
[`src/compile.c`](../src/compile.c). The lexer, the parser and `output.chi` did not change.

## Counts

| File | Lines | What |
| --- | --- | --- |
| `check.chi` | 1,156 | Names and types |
| `emit.chi` | 918 | The C of a program |
| `flow.chi` | 375 | Initialization and flow |
| `subset.chi` | 294 | What is not taken in yet |
| `runtime.chi` | 279 | The C that every program needs |
| `symbols.chi` | 263 | Names as numbers |
| `program.chi` | 190 | The facts about nodes and functions |
| `compile_main.chi` | 152 | The exported functions |
| `numbers.chi` | 145 | Values of literals |
| `types.chi` | 72 | Types |
| `costs.chi` | 41 | Frame costs |
| Together | 3,885 | |
| `compile.c` | 98 | Files, memory, the stack |

Runs of the compiler (`check`) on the new code:

| Run | Result |
| --- | --- |
| 1, 2 | Rejected: E1004, a parameter with the name `loop`. The first repair missed it |
| 3 | Rejected: E4001 twice, E3005, E4017 |
| 4 | Rejected: E5011 three times |
| 5 | Accepted |

Every later change of the code was accepted at its first run. So 3,900 lines had nine
reports, one of them twice, and none about ownership or exclusive access except E5011.

The tests of `.tools/tests` with `test/compile.sh`:

| Result | Files |
| --- | --- |
| The same | 1,024: 614 with errors, 252 that stop, 158 that run to the end |
| Unsupported | 4,129 |
| Different | 0 |
| All | 5,153 |

The most frequent features that are missing: struct 964, array 388, lanes 386, arena 375,
`Option` 252, resource 218, `mut` and `ref` 213, several modules 200. A file counts for the
first one only. Lanes, resources and others will not be taken in, so this number will not
become 0.

More comparisons. All use the official compiler as the judge:

| What | Number | Differences at the last run |
| --- | --- | --- |
| `test/compile.sh --sanitize` | 5,153 files | 0 |
| `test/compile_edge.sh`: own programs, at the limits, very long, very deep | 68 | 0 |
| Test files with random changes, not in this repository | 27,000 | 0 that matter: 3 report another error of the same declaration, which 13.3 allows |
| Random programs without errors, not in this repository | 2,400, and 360 with sanitizers | 0 |
| Amounts of shifts, conditions and other places with 32 expressions each | 576 | 0 |
| Real frames of 269 functions against their costs | 269 | None over the limit; the worst uses 0.44 of its cost, 4 are allowed |

The random programs ran before the last changes of `check.chi`. These changes are about
errors only.

**Can the test fail?** Four wrong compilers were built on purpose. Another code for one
error: 8 files differ. No check of the width of a shift, with `--sanitize`: 27. `select`
reported as unsupported: 18, by the list in `test/compile.txt`. A stop in the compiler
itself: 38.

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| `source, tokens, tree, facts, …, mut out, mut used` in nearly every function of `emit.chi`; `write_operation` has ten parameters | A struct cannot hold a reference or a slice | A struct with the references |
| `let count = facts.functions.rows.len` before a loop, four times | E5011: the range `0..rows.len` holds the rows while the loop runs, also if only another pool of the same struct changes | The range as it was |
| `let h = insert(…)`, eleven times, and one `let first = …` that nobody reads | A result must be used | A statement that says that the result is dropped |
| `parser.nothing`, -1 for no row, in 76 lines | As in steps 2 and 3: an `Option` needs a `match` | A test for `None` as a condition |
| A row of a node, a token, a function, a name and a variable are all `i32` | As in step 3 | An index type bound to one pool |
| A field `wanted` with a type that means "none" and one that means "unknown" | The same as `nothing` | An `Option` that is cheap to compare |
| `write_operator` and `write_operation_name`: chains of `if` with one `write_text` each | A string cannot be returned or stored in a table | A table of strings |
| `if` in place of `select`, where one side can stop | `select` evaluates both values | An `if` with a value |
| `write_integer` splits a `u64` in two parts | `output.write_number` takes an `i64`; there is no function for every integer type without generics | — |

## Errors for code that was right

E5011, three times. The loop ran over the functions, and the call in it changed the facts
about nodes only, but got `mut facts`. The length never changed. The help said what to do.

E4001 at `select(folded, 1, 0)` where a `u64` was needed: the rule is clear (6.2), but the
author expected the literals to take the type of the operand beside the `select`.

The others were real slips: a function used as a value, an `i32` in an `i64` field, a result
that nobody used, a reserved word.

## Bugs

In the Chidoli code:

1. `select(b <= '9', b - '0', …)` computes all its values, so a subtraction overflowed. The
   compiler stopped with R0101 and exit code 4. Found by the first run of the tests, in three
   files. No wrong result was possible: the stop came first.
2. A float literal was copied into the C as it was. Clang cuts an exponent near 32,768 before
   it counts the zeros after the point, so a number with very many zeros became 0 instead of 1.
   Found by a test of section 6. Now the digits begin with one that is not 0.
3. The struct of the arguments had the name `p`, like the pointer to the own parameters. A
   parameter that was passed on as it is did not build. Found by an own program; no test file
   that is taken in does this.
4. Clang warned about `a == a` and `2 ^ 7`. Found by random programs.
5. The `u32` for the amount of a shift is only a default (6.2), but it was passed down into
   calls: `x << wrapping_add(1, 1)` was accepted, and is E4015. Found by the random changes, in
   one of 24,000 files, and there only as another error code. **No official test has this**:
   all 1,024 were the same before the repair. It was the only case in which a wrong program
   was accepted.
6. After a right `main`, the first wrong one had E3002. By 4.7 it has E3006. 13.3 allows both,
   so it was no wrong answer. Found by the random changes.

The last two were found after all tests of the repository had passed.

In the tests: a form of `awk` that macOS does not have, the wrong place of the file name in
the line of a stop, and a header with CRLF. Several own programs had an error of phases 1
to 3, for example `1e10` for `1.0e10`, so they tested nothing of this step. Found by looking
at which errors they gave. A wrong compiler, built on purpose, was put in place while another
comparison used it. That comparison was done again with a copy.

## Findings about the specification and the official compiler

- `defer p[defer].f()` in `main`: the official compiler gives E2001 at the second `defer`,
  this one gives E2001 at the `[`. 13.3 asks for the first anchor, and the official compiler
  itself gives E2001 at the `[` for `defer p[0]`. One of the two is wrong. It belongs to
  the parser, step 2; left as it is.
- 6.2 says that some expected types are only defaults, for literal expressions. No official
  test has a call without a type of its own as the amount of a shift. One is proposed:
  `print(x << wrapping_add(1, 1))` with `x: u32` is E4015.

No other difference was found.

The author once read outside of what the task allowed: the first 80 lines, comments only, of
the script that keeps the test runs in a sandbox. No code of the official compiler was in them.
To count its runs of the compiler, it also read the record of its own session.

## Hard to read

No other agent has read this code yet. What the author looked at longest when reading it again:

- `expect`, `enter`, `follow` and `leave` in `check.chi`: the walk without calls. Which
  operand comes first is decided in one function, and used in another.
- `symbol` in `Fact` has three meanings, by the kind of the node.
- In `emit.chi`, the calls are so long that the text that is written is hard to see.

## Speed and memory

Apple M5, macOS, Apple clang 21. The machine did much other work, so only processor times are
given: medians of 5 to 15 runs, single runs where it says so.

Checking and writing C. `big` is made of random programs: 47,644 lines, 2,070,864 bytes,
630,312 tokens.

| Command | Processor time | For each line |
| --- | --- | --- |
| `out/compile big.chi`, writes 9.5 MB of C | 185 ms | 3.9 µs |
| `out/parse big.chi` | 103 ms | 2.2 µs |
| `chidoli check big.chi`, writes no C | 305 ms | 6.4 µs |
| `out/compile`, empty file | 7 ms | |

The peak memory was 184 MB for `big`, 3.9 kB for each line. For a file with 999,999 tokens
and 2.2 MB it was 262 MB, in 0.30 s (one run). `chidoli check` needed 348 MB for that file.

Building:

| Source | `clang` on the C of `out/compile` | `chidoli build`, all of it |
| --- | --- | --- |
| 54 lines, `fib` | 0.12 s | 0.40 s |
| 4,081 lines | 0.44 s | 1.06 s |
| 47,644 lines (one run) | 10.6 s | 82 s |

The official compiler does more here: it proves checks away, and it checks the real frames.

The programs that come out:

| Program | From `out/compile` | From `chidoli build` |
| --- | --- | --- |
| `fib(42)`, calls | 2.40 s | 2.40 s |
| The longest Collatz sequence below 2,000,000 | 0.51 s | 0.51 s |
| Primes below 6,000,000, by division | 1.01 s | 1.04 s |
| A sum of 300,000,000 `f64` | 0.29 s | 0.29 s |

They are equally fast within the noise. These programs have no arrays, where leaving out
checks matters most.

## The questions of the design

- **What does Chidoli lack for tables of names and types?** Less than expected. A pool with rows
  and an open hash table in a second pool were enough, because names are numbers. What is
  missed is a table of constant strings: the names of the language are in a few
  string literals, which are split into words at the start. Types are only numbers so far; step 6 will tell.
- **Which errors in our own code did the rules of the language find?** Before running: a result
  that nobody used, and an `i32` for an `i64`. While running: the overflow of bug 1. The other
  five bugs were wrong knowledge of a rule or of C, which no rule of the language can see.
- **Building, speed, time and memory for each line:** see above.

## Not tested

Another C compiler than Apple clang: `test/compile.sh --cc` exists, but there was none on the
machine. Another processor than arm64.
