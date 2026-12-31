# Step 6: structs and borrows

2026-12-31, compiler v0.5.0 (`19c06c25`), Claude Opus 5.6. Structs, arrays, strings, global
constants, distinct types, `ref` and `mut`, with the rules for first values, copies and exclusive
access. The author had not written step 5 and had not seen that work. The lexer, the parser and
`output.chi` did not change.

## Counts

| File | Lines | In step 5 | What |
| --- | --- | --- | --- |
| `expressions.chi` | 1,142 | in `check.chi` | Types of expressions, modes, copies |
| `emit.chi` | 930 | 937 | The C of functions |
| `flow.chi` | 453 | 376 | First values and flow |
| `declarations.chi` | 426 | new | Names, structs, constants, heads of functions |
| `data.chi` | 424 | new | The C of types, constants and literals |
| `constants.chi` | 398 | new | The values of constants |
| `numbers.chi` | 386 | 175 | Values of literals |
| `types.chi` | 383 | 72 | The table of types |
| `check.chi` | 372 | 1,199 | Statements, and the order of the passes |
| `program.chi` | 368 | 194 | The facts about nodes and declarations |
| `runtime.chi` | 308 | 279 | The C that every program needs |
| `symbols.chi` | 282 | 263 | Names as numbers |
| `values.chi` | 254 | new | Names, places, literals and temporaries as C |
| `order.chi` | 247 | new | What constants and structs need, cycles |
| `subset.chi` | 233 | 294 | What is not taken in yet |
| `compile_main.chi` | 171 | 152 | The exported functions |
| `texts.chi` | 156 | new | Small pieces of C |
| `state.chi` | 134 | new | What is known while one declaration is checked |
| `borrows.chi` | 121 | new | Exclusive access in one statement |
| `literals.chi` | 120 | new | Types of literals |
| `pairs.chi`, `costs.chi`, `places.chi` | 158 | 41 | A table from two numbers to a row, frame costs, places |
| Together | 7,466 | 3,982 | |

Runs of the compiler (`check`) on the new code, from the first whole module to the end: 34 are
recorded, 18 were rejected. Six of these had only E3006: a module was checked alone, which has
no `main`. The other 12 had ten different reports:

| Code | Reports | What |
| --- | --- | --- |
| E5009 | 4 | A field of `facts` or of `names` was read in the statement that passes the whole as `mut` |
| E3002 | 3 | A local with the name of an imported module or of another local |
| E4001 | 2 | The literals of a `select` are `i64` where an `i32` is needed; an `i64` constant for an `i32` |
| E4020 | 1 | A struct with pools as a field of a struct |

There was no E5011, E6001 or E6002 at all: the detours below were known from the log of step 5.

The tests of `.tools/tests` with `test/compile.sh`:

| Result | Files | In step 5 |
| --- | --- | --- |
| The same | 1,612: 1,024 with errors, 301 that stop, 287 that run to the end | 1,024 |
| Unsupported | 3,541 | 4,129 |
| Different | 0 | 0 |

At the first run 35 were different, at the second 18, at the third none.

More comparisons, all with the official compiler as the judge:

| What | Number | Differences at the last run |
| --- | --- | --- |
| `test/compile.sh --sanitize` | 5,153 files | 0 |
| `test/compile_edge.sh`: own programs, and long, deep and large ones | 134 | 0 |
| `test/compile_stack.sh`: real frames against costs | 1,264 functions in 771 programs, also built for x86-64 | None over the limit; the worst uses 0.25 of what is allowed |
| Test files with random changes, not in this repository | 67,500, of them 16,000 with the last version | 0; 27 of the 16,000 report another error of the same declaration, which 13.3 allows |
| Random programs with structs, arrays, constants, borrows and strings, not in this repository | 2,000 with the last version, 3,000 and 600 with sanitizers before | 0 |

**Can the test fail?** Twelve wrong compilers were built on purpose, in copies of the folder. The
numbers are the differences.

| Wrong on purpose | Official tests | `test/programs` |
| --- | --- | --- |
| Two different indices count as two places (8.7) | 3 | 1 |
| A borrow below another one is free | 1 | 1 |
| The same place twice as `mut` is allowed | 15 | 1 |
| A part may get the first value (8.2) | 20 | 4 |
| An index that is equal to the length is allowed | 17 | 6 |
| A part of a `ref` parameter may change | 14 | 3 |
| A `let` may change in its parts | 2 | 1 |
| An unnecessary copy gets the code of a missing one | 12 | 1 |
| Types may be 16 MiB and one byte | 3 | 1 in the large ones of `test/compile_edge.sh` |
| 1,001 types inside each other are allowed | 0 | 2 in the large ones |
| Bug 13 below is put back | 0 | 1 |
| A constant that a wrong constant needs has no E7001 after 64 MiB | 0 | 1 |

The programs for the second and the last but one were written because the first count was 0.


Most of the author's first own programs for one rule were also looked at with the messages of the
official compiler, not only for being the same. This found several that tested nothing: see "In the tests".

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| Types, fields and the table of pairs are pools side by side in `Facts`, and `add_field` gets three of them | E4020: a struct with a pool cannot be a field of another struct | A struct `Table` that owns its pools |
| `source, tokens, tree, facts, node, mut out, mut used` in most of the 153 heads of functions that take the tokens; `write_operation` has ten parameters | A struct cannot hold a reference or a slice | A struct with the references |
| `parser.nothing`, -1 for no row, in 169 lines | An `Option` needs a `match` | A test for `None` as a condition |
| `let kind = facts.nodes.rows[i].kind` before a call with `mut facts`, four times after an E5009, more often from the start | Exclusive access is decided for the whole statement, though the number is read before the call | The field as an argument |
| `let count = ….len` before a loop, four times | E5011 for a range that belongs to what the body changes | The range as it was |
| `let h = insert(…)` where nobody needs the handle | A result must be used | A statement that drops the result |
| `if` in place of `select`: for structs, where a side can stop, and where literals need a type | `select` works out both sides, and takes only simple values | An `if` with a value |
| `write_operator` and others: chains of `if` with a `write_text` each | A string cannot be returned or stored | A table of strings |

## Errors for code that was right

- E5009, four times, as in the table above. An example is `want(mut facts, node, facts.nodes.rows[i].kind)`:
  the number is copied out before the call changes anything. The help says what to do. It is the most frequent report of this step.
- E4001 at `select(yes, 1, 0)` for an `i32`, again as in step 5.

## Bugs

Found by the official tests, at their first run (35 files):

1. A part `name: value` of a struct literal was written as if it were the value.
2. A literal in brackets never got its type: `[(1)]`, `(1 / 0) + f()`.
3. A `mut` argument was written as a value, not as its address.
4. `filled` for an array without elements left the variable without a value, a warning of clang.
5. A field `Some` or `Arena` had no E3003: predeclared names were left out of the check.
6. `a.len[0] = 1`: the rest behind the E5008 was not checked, and then an E5003 was given twice.
7. `-128 % -1` in a constant of type `i8` was 0 and not E7001.

Found by own programs or by random changes, **after all official tests had passed**:

8. `bad(mut x)` with a doubtful `bad` and an `x` that cannot change had a false E5003. The first
   repair took away right ones, where only the type of the parameter is unknown. No official test has
   either of them.
9. An E9001 for the 64 MiB of constants, though the length was a constant that is declared twice.
10. After that limit, an E7001 for a constant that only a wrong constant needs.
11. The first repair of 9 made a new defect: a name that is declared twice counted as doubtful before
    the other errors were decided. Then `fn second(a: first)` had no error of its own, `second` was not
    doubtful, and its use as a type had a false E3005. Found by the next random changes, in
    three of 24,000 files. While this was repaired, an own program showed two more: an E7001 was missing
    for a constant that a wrong constant needs, and for one that only an array in a body needs.

Found by random programs without errors:

12. A constant with an array in a struct in an array gave C with one pointer declared twice, so it
    did not build. The walk took the part `name: value` and the value for two places.
13. **A wrong result.** `let a: S = b`, where `b` is another constant that is a struct without the need for
    `copy`, stayed zero. Only `copy(b)` was handled. The programs of the author all had arrays in their structs,
    and so has every official test of this.

Found by looking at limits:

14. An array literal with 30,000 values that are no constants took clang 48 s, now 3 s; `chidoli build`
    needs 0.5 s. The C was right.

In no recorded comparison was a wrong program accepted or a right one rejected. Number 12 is a right
program whose C did not build.

In the tests:

- `test/compile_stack.sh` of step 5 made nine programs with `i64(n % 100)` for an `n` that is an `i64`.
  This is E4014, so nine programs with 400 values and less **tested nothing**, and the script counted them as
  "with errors". Now a program made there must have none. 41 of the author's own new ones had one too,
  and were found by this.
- The first random programs were mostly wrong: `1e10`, names such as `i16` for a loop variable, `copy` of plain
  values. 95 of 1,500 ran to the end. After the repair of the generator 2,647 of 3,000 are accepted.
- Some own programs had two errors in one function, or another one than was meant.

## Findings about the specification and the official compiler

- With a doubtful global `a`, the official compiler gives no E4009 for `a / zeroed()` and `a / filled(1)`,
  but gives it for `zeroed() / a`, `a == zeroed()` and `wrapping_add(a, zeroed())`. This compiler gives it for
  all, as 6.2 reads. It is the only known difference. It concerns wrong programs only, and has no official test.
- `bad(mut x)` with an `x` that cannot change: no E5003 if `bad` is doubtful, but one if only the type of its
  parameter is. The text of 17.2 allows to find this out, but no test shows it.
- 12.6 and 17.2 together: which E7001 are reported after the limit of 64 MiB is not said in 12.6. The
  official compiler works out only what the length of an array needs, in bodies too, and not through a constant that
  has an error of its type. Tests are proposed: `test/programs/limit_*.chi`.
- No official test has a constant that is the name of another one of a struct type without `copy` (bug 13).
  One is proposed.
- The E5009 for the length of an array, `f(mut a, a.len)`, surprised the author: the length is known from the type and cannot
  change. The text is clear.
- The rules for 8.2 are simple to build: a variable gets its first value as a whole, so its parts
  need no bits.

## Hard to read

What the author, who had only the code of step 5 and its log, had to read twice:

- `Fact.symbol` has three meanings, by the kind of the node. It has them still, with one more: the field of a
  `.name`.
- What `expect`, `enter`, `follow` and `leave` do with the operands of one operator is told in four places. They are together in
  `expressions.chi` now, with one comment on their order.
- In `emit.chi` the lists of arguments are longer than the text that is written.
- In `symbols.chi` groups of names have an end such as `name_clock_end`. To add a name, one must know all
  uses of the ends.

What helped: "Data" in the design, and the comments with the numbers of the rules. Nothing in the logic
of step 5 had to be guessed.

## Speed and memory

Apple M5, macOS, Apple clang 21. The machine did much other work, so processor times are given, medians
of 5 or 7 runs.

`big` is made of 565 random programs: 58,177 lines, 2,001,527 bytes. It is not in this repository.

| Command | Processor time | For each line | Peak memory |
| --- | --- | --- | --- |
| `out/compile big.chi`, writes 5.7 MB of C | 0.14 s | 2.4 µs | 270 MB |
| `chidoli check big.chi`, writes no C | 0.18 s | 3.1 µs | 128 MB |

The memory follows from the length of the file. It grew since step 5: more facts for each node, and 360 bytes of text
for each node instead of 320.

The programs that come out, with the programs in [`test/speed`](../test/speed):

| Program | This compiler | Official |
| --- | --- | --- |
| `matrix`: arrays in arrays | 0.24 s | 0.23 s |
| `sieve`: an array of 8 MB | 0.75 s | 0.78 s |
| `values`: structs of 72 bytes by value | 0.40 s | 0.40 s |
| `bodies`: an array of structs, a small function in the loop | 0.33 s | 0.16 s |

`bodies` is slower because every function is `noinline`, as step 5 found. The rule of 11.8 is not cheap
here: it needs the frames that the C compiler reports, and a second build. It is left to step 9.

At the limits (one run each):

| Program | `out/compile` | Memory | C |
| --- | --- | --- | --- |
| 999 structs inside each other, with places 999 fields long | below 0.01 s | 12 MB | 134 kB |
| An array of 16 MiB; constants of 64 MiB | below 0.01 s | 2 MB | 11 kB |
| 100,000 constants, each needs the next one | 0.20 s | 248 MB | 3.6 MB |
| 60,000 structs in a circle | 0.05 s | 135 MB | none |
| A struct with 65,536 fields | 0.06 s | 189 MB | 0.7 MB |
| 69,999 types of arrays | 0.19 s | 278 MB | 22 MB |
| A call with 60,000 `mut` | 0.25 s | 299 MB | 3.4 MB |

**Slow C.** Clang needs time with the square of the number of values that go into one variable. A long literal is
written so that this does not happen (bug 14). It still does with 20,000 assignments `a[…] = v` in one
function: 20 s, where `chidoli build` needs 0.7 s. A call with 30,000 `mut` arguments takes more than 50 s
with clang; `chidoli build` needs 40 s.

## The questions of the design

- **What does Chidoli lack for tables of names and types?** A struct that owns pools and is itself part of a larger one. A
  hash table for pairs of numbers was 58 lines, and serves for types, fields and borrowed places.
- **Which errors in our own code did the rules find?** Only names and widths. The ten reports above found no
  defect. All 14 bugs were wrong knowledge of a rule, or a case that was not thought of. In no recorded
  comparison did the compiler itself stop (exit code 4).

## What is not tested

- Other machines and GCC: this step ran only with clang on an ARM Mac.
- Programs with a file of more than 2.4 MB.
- Several errors in one declaration, where the order is free (13.3): such results are counted apart, as "the
  same declarations", and were read only in part.
- The time that clang needs for functions with very many statements about one array, as above.

Once the author ran `out/compile` three times outside of the sandbox by mistake, with its output thrown
away. One more such command was stopped by the tools.
