# Step 7: unions and match

2026-12-31, compiler v0.5.0 (`19c06c25`), Claude Opus 5.6. Unions, `Option`, `Result`, `match`, `?`,
`defer`, `ok_or` and the `checked_` functions, with their errors, flow, sizes, frame costs and C. Before that,
as a commit of its own, the tables of the compiler got the size that a program needs. The author had
written neither step 5 nor step 6 and had not seen that work.

## Counts

| File | Lines | In step 6 | What |
| --- | --- | --- | --- |
| `parser.chi` | 1,489 | 1,452 | The tree; only `defer` changed, and the names of cases |
| `expressions.chi` | 1,409 | 1,142 | Types of expressions, modes, copies |
| `emit.chi` | 1,318 | 930 | The C of functions |
| `lexer.chi` | 1,063 | 1,037 | Tokens; now with the numbers of names |
| `types.chi` | 558 | 383 | The table of types |
| `check.chi` | 533 | 372 | Statements, patterns, and the order of the passes |
| `flow.chi` | 511 | 453 | First values and flow |
| `declarations.chi` | 504 | 426 | Names, structs, unions, constants, heads of functions |
| `data.chi` | 473 | 424 | The C of types, constants and literals |
| `program.chi` | 411 | 368 | The facts about nodes and declarations |
| `runtime.chi` | 331 | 308 | The C that every program needs |
| `values.chi` | 278 | 254 | Names, places, literals and temporaries as C |
| `symbols.chi` | 278 | 282 | Names as numbers |
| `subset.chi` | 193 | 233 | What is not taken in yet |
| `texts.chi` | 171 | 156 | Small pieces of C |
| `state.chi` | 144 | 134 | What is known while one declaration is checked |
| `pairs.chi` | 72 | 58 | A table from two numbers to a row |
| The other modules of `out/compile` | 1,595 | 1,589 | |
| Together, with lexer and parser | 11,331 | 10,001 | |

Runs of the compiler (`check`) on the new code: 20 are recorded, 6 were rejected:

| Code | Reports | What |
| --- | --- | --- |
| E5009 | 2 | A field was read in the statement that passes the whole as `mut`: once while the tables were made smaller, once as `state.report(mut s, select(s.constant, …))` |
| E1004 | 2 | A field was named `case`, a reserved word. The first repair by a script changed nothing, so the same report came again |
| E3002 | 3 | A local `largest`, and two parameters `start`, which are also functions of the module |

Runs of `out/format` and builds without a change of the source are not counted.

The tests of `.tools/tests` with `test/compile.sh`:

| Result | Files | In step 6 |
| --- | --- | --- |
| The same | 2,113: 1,321 with errors, 307 that stop, 485 that run to the end | 1,612 |
| Unsupported | 3,040 | 3,541 |
| Different | 0 | 0 |

At the first full run 3 were different.

More comparisons, all with the official compiler as the judge:

| What | Number | Differences at the last run |
| --- | --- | --- |
| `test/compile.sh --sanitize` | 5,153 files | 0 |
| `test/compile_edge.sh`: own programs, and long, deep and large ones | 400 programs | 0 |
| `test/compile_stack.sh`: real frames against costs | 1,902 functions in 1,038 programs, 63 of them with large payloads, arms, ways out and deferred calls; also built for x86-64 | None over the limit; the worst uses 0.37 of what is allowed |
| Test files with random changes, not in this repository | 73,000, of them 30,000 near the end | 1 of the 30,000, bug 8 below, repaired since. 16 more report another error of the same declaration, which 13.3 allows |
| Random right programs with all features so far, not in this repository | 3,000, the last 1,500 with sanitizers: 1,332 ran, 17 of these to a stop, and 168 were rejected for a constant out of range | 0 |
| Random wrong programs of ten functions, most with one wrong statement, not in this repository | 3,100 programs | 0. 105 functions report another of their errors, which 13.3 allows |
| The same with doubtful names of every kind (17.2) | 300 programs | 45 functions have an error in only one of the two compilers: see "Known differences" |

**Can the test fail?** Wrong compilers were built on purpose. The numbers are the differences in the 501
official tests that this step added, and in `test/small_programs.txt`.

| Wrong on purpose | Official tests | Small programs |
| --- | --- | --- |
| Only the last arm counts for first values | 2 | 0 |
| An arm begins with the values that the one before gave | 5 | 0 |
| The end is reached after arms that all leave | 3 | 1 |
| No E4025 | 6 | 1 |
| E4026 only if two cases are missing | 7 | 1 |
| `match` on a place that needs `copy` is allowed | 3 | 2 |
| A union is as large as all its payloads together | 29 | 2 |
| Every payload begins at byte 4 | 2 | 1 |
| A union without payloads has the depth 0 | 0 | 0; 1 in the large ones of `test/compile_edge.sh` |
| Only the last `defer` runs | 4 | 2 |
| `return` forgets to say its way when only an outer block has a `defer` | 0 | 1 |
| `return` runs only the calls of the innermost block | 2 | 0 |
| `break` also runs the calls outside of the loop | 0 | 1 |
| `?` is no way out for the `switch` after the calls | 3 | 1 |
| `?` takes `None` for `Some` | 31 | 2 |
| `ok_or` the wrong way round | 5 | 1 |
| `?` puts the error at the place of the payload of `Ok` | 1 | 1 |
| A payload costs nothing in the frame | 1 | 0 |
| `?` in a deferred call is allowed | 5 | 1 |
| E4028 in place of E4027 | 10 | 1 |
| `checked_mul` adds | 17 | 1 |
| Two types with an unknown length are different | 0 | 1 |
| The cases in the C are shifted by one | 149 | 2 |

"Small programs" counts files; one file has many functions. The programs for `break`, for the way of `return`
and for the depth were written because the first count was 0. Two more changes had no effect at all, because they change
nothing: a `defer` reads its call also if it is read as a whole statement, and the cases seen by an outer
`match` are always cleared before.

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| `round, inner, last, gives` in the struct `Around`, passed down by value to every function of `emit.chi` that can meet a `?` | An expression can leave the function, so all that writes one must know the way out. 21 functions have eight parameters or more | A context with the references in it |
| `way_end`, `way_break`, … as constants with numbers, and an array of four `bool` | They are compared, are an index, and are written as numbers into the C. A union has no `==` and no number | A union without payloads that can be compared and counted |
| `case_some = 1`, `parser.nothing` for no case, `type_none` for no payload | They are stored in rows and asked for in conditions. With an `Option` each question is a `match` | A test for `None` as a condition |
| The types of a union's cases are in the pool of fields, with a number `first` and a count | A struct with a list cannot be in a pool | A list for each union |
| `let number = types.case_of(…)` before a call with `mut facts` | Exclusive access is decided for the whole statement | The call as an argument |
| Types are walked with `parent` and `next`, not by functions that call themselves | The stack of a library is bounded, and types can be as deep as the file | Recursion |

`src/` itself uses `Option`, `Result`, `match` and `?` only where files are read or where numbers can be too large: 15
statements in all of `src/`, as many as before this step.

## Errors for code that was right

- E5009 for `state.report(mut s, select(s.constant, 7002, 5010))`: the field is read before the call begins.
  This is still the most frequent one.
- E4014 in the author's test programs: `i64(n)` for an `n` that is an `i64`. A program that makes programs for several
  types meets it each time.

## Bugs

Found by the official tests, at their first full run (3 files):

1. `f(mut None)` stopped the compiler (R0201, exit code 4) in the check of borrows. `None` is an expression with a
   name and no place.
2. The same file, after that: no E5003 for `mut None`.
3. **A defect of step 6**: a constant without a declared type in a circle kept the type of its value. Then
   `[n]u8` made the struct wrong and doubtful, and errors elsewhere were lost.

Found **after all official tests had passed**:

4. `let a = Option(1)` had E3005 in place of E7002. Found by random changes.
5. `case 3: return result;` in blocks where nothing returns. Only a warning of clang with `-Wall`, found by random right
   programs; the scripts do not use `-Wall`.
6. `mut None` for a parameter of an unknown type had a false E5003. Found by random programs with doubtful names.
7. **A defect of step 6**: E6001 for a value whose type or expected type has an unknown length. Whether it fits is
   not known, so nothing is reported. Found in the same way.
8. **An older defect of the parser**: `defer p[p.f()]` was E2002 at the inner call, and is E2001 at the `[`. The specification
   does not say how what follows `defer` is read; 96 small programs found it out. Found by random changes.

In no recorded comparison was a wrong program accepted, or a right one rejected, or did a right one do something else.

In the tests:

- Of the author's own first programs for questions about doubtful names and `?`, six tested nothing: a statement began on
  the line of an arm (E2006), `??` is an error of the lexer (E1003), and functions had the names of the locals (E3002).
  All were seen by reading the codes, not by the comparison, which said "the same".
- The first 300 random wrong programs had a doubtful type as a plain parameter. That is E3001 in every function, so only
  names were tested.
- In the generator, arms were written with `=>`, and loop variables were named `i8`.
- 61 of the first 63 new programs for `test/compile_stack.sh` had an error. The script counts that as a
  difference since step 6, so it was seen at once.

## Known differences

With doubtful names (17.2) the two compilers do not agree whether a value has a type when a *part* of it is
unknown: `let x: i32 = Fine.R(bad())` with an error in the head of `bad` has an E4001 here, because the
union is known. The official compiler gives none. 13.3 says that an expression that contains an error has an unknown type, so
the official one is right. This is the same rule for struct literals, `Some` and others, and is a defect since step 6.
It is not repaired here, because a review of step 6 changes this rule at the same time. All such programs
are wrong ones, and both compilers reject them.

`let x = [d]`, where `d` is an array of unknown length, has an E6001 here and none there.

## Findings about the specification and the official compiler

- 13.3 allows any one error of a function. This compiler checks all patterns of a `match` before the first arm, and
  the types of `ok_or` after both arguments, so it often reports another one than the official compiler.
- 14.15 asks that arms that leave to the same point share a label. This compiler does not do it, and up to 2,500 arms
  there is no difference in time.
- No official test has: a `break` out of a loop with a `defer` around the loop; a `return` in a block without a
  `defer` after an inner block that had one; a union at the limit of depth whose innermost one has no
  payload; `mut None` for an unknown type; an array of unknown length that needs `copy`. They are proposed:
  `ways_out_of_loops`, `q8_…` and `q9_…` in `test/small_programs.txt`.
- The text decided every other question. 7.12, 8.6 and 10.8 could be written down in C as they stand.

## Hard to read

What the author had to read twice, in code of steps 5 and 6:

- `Fact.symbol` has by now five meanings, by the kind of the node.
- Which token of a node is its name, its first and its last one is known only from the parser. A pattern and
  a case value have three names; the new functions `case_token` and `payload_token` say it in one place.
- `name_checked_end` and similar ends in `symbols.chi`: a new name in the middle moves a group. The author added
  `Option` to a range, and bug 4 was the result.
- Heads of functions with seven to ten parameters in `emit.chi`. The order must be known by heart.

What helped: "Data" in the design, the comment on the order of `enter`, `follow` and `leave`, and that costs, borrows and the C
ask for "a node that declares a local". A pattern became one, and most of these modules needed no change.

## Speed and memory

Apple M5, macOS, Apple clang 21. The machine did much other work, so processor times are given.

**The tables.** The same file of 2,207,382 bytes, 21 runs of each in turn. It has no feature of step 7. It is
not in this repository.

| Command | Processor time, median | Smallest | Peak memory |
| --- | --- | --- | --- |
| `out/compile` of step 6 | 88.7 ms | 84.2 ms | 283.0 MB |
| `out/compile` now, with step 7 | 62.6 ms | 62.0 ms | 65.3 MB |
| `chidoli check`, writes no C | 130.2 ms | 116.2 ms | 131.7 MB |

- The sets of `flow.chi` had 4 million rows for the worst file of this length. Now a first walk finds the function with the
  most variables, and the pool gets what this one needs.
- The table of names had over 2 million places. Now it has at most 65,536 heads of chains. The table of pairs
  that step 6 added for types and fields had the same defect and got the same repair.
- The lexer keeps the number of a name, so nobody looks it up again. Columns are only worked out for an error or a place of a stop.

All 5,011 outputs for the test files and own programs were the same bytes before and after.

**At the limits** (one run each, processor time):

| Program | `out/compile` | C | clang | `chidoli build` |
| --- | --- | --- | --- | --- |
| A `match` with 1,000 arms, most leave the function or the loop | 0.02 s | 0.2 MB | 0.4 s | 0.4 s |
| 2,500 arms | 0.01 s | 0.5 MB | 1.8 s | 1.7 s |
| 5,000 arms | 0.01 s | 1.0 MB | 14.1 s | 8.5 s |
| 5,000 arms and two `defer` | 0.01 s | 1.1 MB | 7.6 s | 11.0 s |
| 3,000 `defer` in one block, with 6,000 ways out between them | 0.01 s | 1.5 MB | 4.7 s | 6.8 s |
| A union with 65,536 cases, and a `match` on it | 0.07 s | 3.6 MB | 0.2 s | 0.5 s |
| 999 unions inside each other | 0.01 s | 0.1 MB | 0.1 s | 0.3 s |
| An array literal of 10,000 `Option`s made from a variable | below 0.01 s | 0.7 MB | 7.9 s | 0.5 s |

The last one is slow C: each element is made in a variable of its own and then copied, and clang needs the square of their
number. It was not repaired. A value could be made at its place, but a part of an array literal can also read the
array that is assigned.

## What is not tested

- Other machines and GCC. `test/compile_stack.sh` also ran for x86-64, only the reports.
- Payloads that are slices, handles or pools, and unions of another module: steps 8 and 9.
- Several errors in one function, where the order is free (13.3).
