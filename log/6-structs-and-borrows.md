# Step 6: structs and borrows

2026-12-31, compiler v0.5.0 (`19c06c25`), Claude Opus 5.6. Structs, arrays, strings, global
constants, distinct types, `ref` and `mut`, with the rules for first values, copies and exclusive
access. The author had not written step 5 and had not seen that work. The lexer, the parser and
`output.chi` did not change.

## Counts

| File | Lines | In step 5 | What |
| --- | --- | --- | --- |
| `expressions.chi` | 1,291 | in `check.chi` | Types of expressions, modes, copies |
| `emit.chi` | 930 | 937 | The C of functions |
| `flow.chi` | 453 | 376 | First values and flow |
| `declarations.chi` | 498 | new | Names, structs, constants, heads of functions |
| `data.chi` | 424 | new | The C of types, constants and literals |
| `constants.chi` | 398 | new | The values of constants |
| `numbers.chi` | 386 | 175 | Values of literals |
| `types.chi` | 420 | 72 | The table of types |
| `check.chi` | 372 | 1,199 | Statements, and the order of the passes |
| `program.chi` | 373 | 194 | The facts about nodes and declarations |
| `runtime.chi` | 308 | 279 | The C that every program needs |
| `symbols.chi` | 282 | 263 | Names as numbers |
| `values.chi` | 254 | new | Names, places, literals and temporaries as C |
| `order.chi` | 264 | new | What constants and structs need, cycles |
| `subset.chi` | 233 | 294 | What is not taken in yet |
| `compile_main.chi` | 171 | 152 | The exported functions |
| `texts.chi` | 156 | new | Small pieces of C |
| `state.chi` | 137 | new | What is known while one declaration is checked |
| `borrows.chi` | 121 | new | Exclusive access in one statement |
| `literals.chi` | 120 | new | Types of literals |
| `pairs.chi`, `costs.chi`, `places.chi` | 158 | 41 | A table from two numbers to a row, frame costs, places |
| Together | 7,749 | 3,982 | |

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
| `test/compile_edge.sh`: own programs, and long, deep and large ones | 146, of them 12 new after the review | 0 |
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
  all, as 6.2 reads. It concerns wrong programs only, and has no official test. Another known difference is in
  "Independent checks and review".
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

- What has no type "because of an error" (13.3) is not said in full. In `f(f(bad))` with a doubtful `bad` the inner
  call has no type, but the outer one has: `let a: i32 = f(f(bad))` is E4001 for a `f` that gives an `i64`. A field
  of unknown type gives an unknown value, but `f(b.x)` still has the type of the result. And as the length of an
  array, `[One{x: bad}]i32` is E4010: only the name of the struct counts there. Tests are proposed:
  `unknown_arguments.chi`, `misplaced_literals.chi` and `lengths_wrong.chi` in `test/programs`.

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

## Independent checks and review

Two checks were made at the commit e7ef4e1 by others than the author, and one more by the author after them.

**Random programs with many errors.** An independent checker made 4,290 programs with errors in several
declarations. 30 of them had other errors than the official compiler reports. None of these was a right
program, and the programs that ran did the same, also with sanitizers.

**Review.** A reviewer proved two defects, both in programs that are wrong already:

1. False E4001 after a doubtful name in a literal of an array or a struct: `let filled = 1`, then
   `A{a: filled(1)}`.
2. A missing E4001: a call lost the type of its result if the type of an argument was unknown.

**GCC**, run by the coordinator: 618 programs do the same at `-O2`, and 617 with sanitizers. The one left,
`stack_large_temporary_stop.chi`, has the right exit code and one more warning of the sanitizer. The
largest frame uses 0.31 of what is allowed.

The causes, each found by small programs:

| Cause | Now | Test in `test/programs` |
| --- | --- | --- |
| "Has an error" and "type is not known" were one thing | Two facts of a node, `failed` and an unknown type | `unknown_arguments`, `misplaced_literals`, `doubtful_parts`, `doubtful_parts_more` |
| Arrays of unknown length were compared as if the length were known | Neither equal nor different | `lengths_unknown` |
| A distinct type with an unknown base, a constant with an unknown declared type | Unknown | `types_unknown` |
| `copy` of something unknown, or of a struct with an unknown field | No report, and the type is unknown | `copies_unknown` |
| Constants in a cycle | The written type can be used, one that is not written cannot (6.10) | `cycles_of_constants` |
| A field that repeats a name took part in a cycle; the need for `copy` in a cycle depended on the order | It is no field; found after the walk | `cycles_of_structs`, `values_missing` |
| A second operand was checked against a first one without type | It is checked alone | `second_operands_wrong` |
| A struct as a length | Only its name counts | `lengths_wrong` |
| A constant was evaluated though another one in it had an error | Not evaluated | `values_missing` |

**Why the tests missed them.** The random changes of the author put one to three errors into programs that were
right. So a value that follows from an error was hardly ever used by another declaration. The tests of doubtful
names used them as operands and as arguments, but not in literals, and not every built-in name.

**The advice of the reviewer** was one rule, "does this expression have an error", in place of exceptions for each
kind of node. It is followed in part: `failed` is that rule, and it is found in one function, `has_failed`. The
exceptions that are left in it are what the official compiler shows, such as a literal whose parts do not fit.

**New comparisons**, with the last version unless something else is said:

| What | Number | Differences |
| --- | --- | --- |
| The programs of the checker | The 30 that were different | 0 |
| Random programs of many small declarations that use each other, most of them wrong | 12,000, of them about a tenth with errors of syntax only | 1 |
| Each kind of doubtful name in 17 places and 10 uses | 2,880 programs | 0 |
| One expression with a doubtful name in each place | 11,681 | 0 |
| Test files with random changes, the old way | 6,000, and 300 with sanitizers | 0; 22 report another error of the same declaration |

The random programs were run again after each repair, with new ones each time. The rounds before the last had 5
in 1,500, 3 in 6,000, 0 in 8,000, 3 in 8,000 and 2 in 12,000.

**Still different**, the one of the 12,000, reduced:

```text
let c0: S1
let c1: [c2]b
struct S1 {
    x: [c1]i32
}
let c2: S1 = copy(copy(c2))
```

The official compiler reports E7002 at the inner `copy`, this one does not. `S1`, `c1` and `c2` are a cycle, and
`b` is no type. It is not repaired: without the unknown `b` both report the same, and the rule behind it was not found.

For the 1,612 official tests that are taken in, and for `big` below, the output is the same byte for byte as at e7ef4e1. The
time for `big` is the same within the noise.

**After the repairs**, at 54a69c7, the coordinator repeated the independent checks. The random checker made
8,580 programs with four seeds, two of them those of the first run, and none was different. In 269 of them another
error of the same declaration was reported, which 13.3 allows. GCC gave the same as before the repairs.

The compiler was run 23 more times on its own code for these repairs, one of them with an error: E5009, a
field of `facts` that was read in the statement that changes it.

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

- Other machines than an ARM Mac with clang and an x86-64 Linux machine with GCC.
- Programs with a file of more than 2.4 MB.
- Several errors in one declaration, where the order is free (13.3): such results are counted apart, as "the
  same declarations", and were read only in part.
- The time that clang needs for functions with very many statements about one array, as above.

Once the author ran `out/compile` three times outside of the sandbox by mistake, with its output thrown
away. One more such command was stopped by the tools.
