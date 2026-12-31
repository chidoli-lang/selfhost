# Step 7: unions and match

2026-12-31, compiler v0.5.0 (`19c06c25`), Claude Opus 5.6. Unions, `Option`, `Result`, `match`, `?`,
`defer`, `ok_or` and the `checked_` functions, with their errors, flow, sizes, frame costs and C. Before that,
as a commit of its own, the tables of the compiler got the size that a program needs. The author had
written neither step 5 nor step 6 and had not seen that work.

The work began at 16:30. The first code, the tables, was accepted at 16:35, the first code of step 7 at
16:56. This log was first written at 18:20. From 18:21 on the repairs of step 6 were merged, see "The merge". From 20:13
on the results of independent checks and of a review were repaired, see "Independent checks and review". Unless a line says
something else, the numbers in the other sections are from before that.

## Counts

| File | Lines | In step 6, after its review | What |
| --- | --- | --- | --- |
| `expressions.chi` | 1,620 | 1,291 | Types of expressions, modes, copies |
| `parser.chi` | 1,509 | 1,452 | The tree; only `defer` changed, and the names of cases |
| `emit.chi` | 1,318 | 930 | The C of functions |
| `lexer.chi` | 1,063 | 1,037 | Tokens; now with the numbers of names |
| `types.chi` | 621 | 420 | The table of types |
| `declarations.chi` | 587 | 498 | Names, structs, unions, constants, heads of functions |
| `check.chi` | 533 | 372 | Statements, patterns, and the order of the passes |
| `flow.chi` | 511 | 453 | First values and flow |
| `data.chi` | 473 | 424 | The C of types, constants and literals |
| `program.chi` | 419 | 373 | The facts about nodes and declarations |
| `runtime.chi` | 331 | 308 | The C that every program needs |
| `symbols.chi` | 278 | 282 | Names as numbers |
| `values.chi` | 278 | 254 | Names, places, literals and temporaries as C |
| `subset.chi` | 195 | 233 | What is not taken in yet |
| `texts.chi` | 171 | 156 | Small pieces of C |
| `state.chi` | 150 | 137 | What is known while one declaration is checked |
| `pairs.chi` | 72 | 58 | A table from two numbers to a row |
| The other modules of `out/compile` | 1,622 | 1,606 | |
| Together, with lexer and parser | 11,751 | 10,284 | |

Runs of the compiler (`check`) on the new code: 48 are recorded, 9 were rejected. 19 and 3 of them belong to the merge, 9 and 0 to
the repairs after the checks:

| Code | Reports | What |
| --- | --- | --- |
| E5009 | 2 | A field was read in the statement that passes the whole as `mut`: once while the tables were made smaller, once as `state.report(mut s, select(s.constant, …))` |
| E1004 | 2 | A field was named `case`, a reserved word. The first repair by a script changed nothing, so the same report came again |
| E3002 | 4 | A local `largest`, two parameters `start` and a local `is_struct`, which are also functions of the module |
| E5011 | 1 | `table.rows` was changed in a loop over `0..table.rows.len` |
| E2007 | 1 | Not the language: a file still had the marks of a conflict from the merge |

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
| `test/compile_edge.sh`: own programs, and long, deep and large ones | 428 programs | 0 |
| `test/compile_stack.sh`: real frames against costs | 1,038 programs, with 1,894 functions at the last count, before the merge; also built for x86-64 | None over the limit; the worst uses 0.37 of what is allowed |
| Test files with random changes, not in this repository | 73,000, of them 30,000 near the end | 1 of the 30,000, bug 8 below, repaired since. 16 more report another error of the same declaration, which 13.3 allows |
| Random right programs with all features so far, not in this repository | 3,000, the last 1,500 with sanitizers: 1,332 ran, 17 of these to a stop, and 168 were rejected for a constant out of range | 0 |
| Random wrong programs of ten functions, most with one wrong statement, not in this repository | 3,100 programs before the merge, 1,000 after it | 0. Of the last 1,000, 34 functions report another of their errors, which 13.3 allows |
| The same with doubtful names of every kind (17.2) | 300 programs before the merge, 1,500 after it | Before: 45 functions. After: 0 |
| Each doubtful or unknown value in each form and each use, not in this repository | 231,840 functions and 57,960 constants | 0. 168 report another of their errors |
| Random programs of many small wrong declarations that use each other, not in this repository | 24,000 | 1: see "Known differences". In 9,059 declarations another error of the same one is reported |

**Can the test fail?** Wrong compilers were built on purpose. The numbers are the differences in the 501
official tests that this step added, and in `test/small_programs.txt` with four unions at the limit of depth.

| Wrong on purpose | Official tests | Small programs |
| --- | --- | --- |
| Only the last arm counts for first values | 2 | 0 |
| An arm begins with the values that the one before gave | 5 | 1 |
| The end is reached after arms that all leave | 3 | 2 |
| No E4025 | 6 | 2 |
| E4026 only if two cases are missing | 7 | 1 |
| `match` on a place that needs `copy` is allowed | 3 | 4 |
| A union is as large as all its payloads together | 29 | 2 |
| Every payload begins at byte 4 | 2 | 1 |
| A union without payloads has the depth 0 | 0 | 0; 1 in the large ones of `test/compile_edge.sh` |
| Only the last `defer` runs | 4 | 2 |
| `return` forgets to say its way when only an outer block has a `defer` | 0 | 1 |
| `return` runs only the calls of the innermost block | 2 | 1 |
| `break` also runs the calls outside of the loop | 0 | 1 |
| `?` is no way out for the `switch` after the calls | 3 | 1 |
| `?` takes `None` for `Some` | 31 | 2 |
| `ok_or` the wrong way round | 5 | 1 |
| `?` puts the error at the place of the payload of `Ok` | 1 | 1 |
| A payload costs nothing in the frame | 1 | 0 |
| `?` in a deferred call is allowed | 5 | 1 |
| E4028 in place of E4027 | 10 | 1 |
| `checked_mul` adds | 17 | 1 |
| Two types with an unknown length are different | 0 | 9 |
| The cases in the C are shifted by one | 149 | 3 |

"Small programs" counts files; one file has many functions. The programs for `break`, for the way of `return`
and for the depth were written because the first count was 0. Two more changes had no effect at all, because they change
nothing: a `defer` reads its call also if it is read as a whole statement, and the cases seen by an outer
`match` are always cleared before.

The same for the rules that came with the merge, only against `test/programs` and `test/small_programs.txt`:

| Wrong on purpose | Programs that see it |
| --- | --- |
| A case with an unknown expected type has not failed | 1 |
| A case has failed if the type of a part is only not known | 1 |
| `ok_or` is like the cases | 1 |
| `Some` of a value of unknown length has a type | 1 |
| The parts of a case of a union do not count | 1 |
| `S.A(1)` uses the struct `S` | 2 |
| The need for `copy` of a union in a circle is not found afterwards | 1 |
| A case that repeats a name counts in a circle | 1 |
| The written type of a constant in a circle is not known early | 1 |
| A value of unknown length fits its required type; or it has no type even if the two differ | 2; 1 |
| No E5003 for `mut None` | 2 |
| The types of fields from the first pass stay; or a case without payload has an unknown one | 1; 1 |
| `distinct Result[…]`, and `distinct Option[…]` with a doubtful `Option`, are allowed | 2; 2 |
| A misplaced part of a case of a union does not count | **0** |
| What was known about `copy` is not forgotten for unions; for structs it is seen | **0** |
| A second operand after one of unknown type is not checked alone, where a length is unknown | **0** |

The last three had 0 again after the repair of the small programs, and 6,000 new random programs for each one showed no
difference either. Many of the others had 0 at the first count. Programs for five were found by letting the random programs run against the
wrong compiler, and by reducing what differed. Two more changes showed code that had no effect; it was removed.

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

Found **after the merge** of the repairs of step 6:

9. `None` in a constant, and `Option[…]` in the new walk over types, stopped the compiler (R0201). The merged code asks every name
   for its declaration, and these have none. Found by the first run of `test/compile.sh`.
10. The second pass, with doubtful names, began with the types of fields that the first one had found. In a circle an
    error was reported that follows from another one. Found by many wrong declarations, and a defect of step 6 too.
11. `-zeroed()` with a required type of unknown length was E4002, and `mut None` lost its E5003 again. Found in the same way,
    and by the official tests.
12. The first repair of 11 went too far: a value of quite another kind lost its E4001. Found by the next 12,000 programs.
13. The author's repair of 10 gave a case *without* a payload an unknown type, so `V.B` was a false E4007. Same way.
14. `distinct Option[str]`, where `Option` is doubtful, had an E4020. Same way.
15. In a constant, `S.A(1)` for a struct `S` counted as a use of `S`, and made a circle. Same way.

In no recorded comparison was a wrong program accepted, or a right one rejected, or did a right one do something else.

In the tests:

- The first form of the large comparison of forms and uses had a doubtful name at the head of every function. All 3,159
  functions reported only this name, and "0 differences" said nothing.
- The first new program for doubtful cases had 36 errors. Only 20 are reported (17.1), so 16 were not compared. It
  is three files now.
- Of the author's own first programs for questions about doubtful names and `?`, six tested nothing: a statement began on
  the line of an arm (E2006), `??` is an error of the lexer (E1003), and functions had the names of the locals (E3002).
  All were seen by reading the codes, not by the comparison, which said "the same".
- The first 300 random wrong programs had a doubtful type as a plain parameter. That is E3001 in every function, so only
  names were tested.
- In the generator, arms were written with `=>`, and loop variables were named `i8`.
- 61 of the first 63 new programs for `test/compile_stack.sh` had an error. The script counts that as a
  difference since step 6, so it was seen at once.

## The merge

The review of step 6 found that an unknown type has two causes: the expression has failed, or only its type is not
known. This step had been written against the older rule. Five files had conflicts, and most of the work was not in
them: each new kind of node needed a decision, and the specification does not make it. It says that an
expression with an error has no type (13.3), but not which part of a value counts. The table "Data" in
`docs/compiler.md` has the answer. It was found with 1,000s of small programs, not by reading:

- `V.A(x)`, `Some`, `Ok`, `Err` and `filled` are like literals. `ok_or`, `?` and the `checked_` functions are like operators.
- `None`, and the other cases, have failed if the expected type is unknown.
- A value whose type has an unknown length has a type, but `Some` of it, or an array of it, has none.

## Independent checks and review

Another checkout of the state after the merge was checked by others: all official tests, also with sanitizers, `test/compile_edge.sh`,
`test/compile_stack.sh` and the tests of parser and formatter had 0 differences, and 822 programs did the same with GCC 15.2.
No wrong program was accepted and no right one rejected. An independent generator of wrong programs found 6 differences in 9,676
programs, and a review found three more things. The repairs were made from 20:13 to 23:54. The work was interrupted from 21:07 to 23:26, because the machine was
needed for a measurement. These 139 minutes are not working time: 82 minutes are left. Other checks ran on the machine at the same
time, so nothing in this section is a measurement of speed. The source of the compiler was checked 7 times after changes, and no check was refused.

**A. Extra errors for values of a partly unknown type** (all 6). In

```text
let n: i32 = "s"
struct T {
    a: [n]u8
}
struct H {
    one: Option[T]
}
fn f(x: ref H) {
    let a = x.one
}
fn g(x: ref Option[T]) {
    let a = x
}
```

`g` has an E6001 and `f` has none. In `f` it is not known whether the value needs `copy`, so `copy(x.one)` has no type
either, and `let a: i32 = copy(x.one) & true` has no error. The rule: the type is written as that of a field, a payload or a constant, it
is an `Option` or a `Result`, or has one in it, and its size is unknown because of a struct or a union in it. A length that is unknown where the type is written does not
count. All else about the type is known: `let a: bool = x.one` is an E4001 in both.

The first two forms of the rule were wrong. They asked how deep the unknown part is. The programs that seemed to say so had an error in the
head of the declaration in between, and then its name is doubtful, which is another rule. What helped was to change
one thing at a time: the part, how it is nested, the order of declarations, the place of the type, and the use. The rule was also written as a
small model outside of the compiler and compared with the official one, so an error in the rule and one in the code could be told apart.
It was known as an open point before, with the note "the rule was not found", and "in the random programs this did not appear". The author's generator
made such types too rarely.

**B. A wrong `defer`** (review). `defer U.B(1)` was E2001 at the `(` in place of the `.`, and `defer P{a: 1}.b(1)` was E2001 and not E2002. The reader of
what follows `defer` took any name before a `(` for a function. It was a step back against the version before, and in the
formatter too. Bug 8 above was in the same function. This time all of 63 heads with each of 24 tails were compared: 178 of
1,512 were different before, 0 are now. One of them was not in the review: `defer if.g(1)`.

**C. Small programs that tested nothing** (review). Ten had the statement on the line of the `{`, so only E2006 appeared. Two about flow
had no `main`, and flow is checked only without earlier errors, so 26 functions tested nothing. One had more than 20 errors. The author found
two more of the first two kinds and one more of the last. The comparison had said "the same" for all of them, and this log had
counted them. All 16 are repaired; the two long ones are two programs each. All give the same as the official compiler. `test/compile_edge.sh`
now takes a program for different if it gives only E3006, only E2006 or more errors than are reported. The same defect was in the
script itself: a program named `long_…` that both reject was counted as "both accept it". With this repaired, 6 long programs failed at once, 4 of them
from earlier steps: three had functions named `f32` and `f64`, two had more than 1,000,000 tokens, and one a line
break before a `)`. They are repaired, and accepted by both.

The author's script for these repairs lost the first small program and half of the explanation at the head of the file. The tests passed. It was seen because the number
of programs was one too small.

**D. `Some[i32]` as a type** (review) was "unsupported". It is E3005 at the name, like `copy[u8]` and all names of that kind.

New tests: `written_outside.chi` and `written_outside_more.chi` with 47 functions, each use beside its counterpart one small step
apart, and 16 small programs. Wrong compilers for them:

| Wrong on purpose | Programs that see it |
| --- | --- |
| No second row for fields and payloads | 2 |
| No second row for constants | 1 |
| A length that is unknown there counts too | 1 |
| The two rows are different types; or two arrays of them | 1; 1 |
| `defer if.g(1)` begins with an operand | 1 |
| The `(` after a case, or the `{` after a name, does not belong to the operand | 2; 4 |
| Names that are no types are unsupported with brackets | 1 |

Three more changes had no effect in these programs, in 6,000 random ones for two of them, and in the maps below. Their code was removed.

The wrong compilers of the first table under "Counts" were counted again with the repaired small programs, and the numbers there are the new ones. An arm
that begins with the values of the one before is seen now, by a program that had no `main` until then. The three changes with **0** in the second
table are still not seen by any test in the repository.

Checks after the repairs:

| What | Number | Differences |
| --- | --- | --- |
| `test/compile.sh`, and with `--sanitize` | 5,153 files each: 2,113 the same, 3,040 unsupported | 0 |
| `test/compile_edge.sh` | 448 programs | 0 |
| `test/compile_stack.sh`, and built for x86-64 | 1,038 programs each | 0 |
| The tests of lexer, brackets, parser and formatter, and their edge scripts | all | 0 |
| The 6 programs, and 15 small ones beside them | 21 | 0, but 3 of the 6 report another error of the same declaration or do not count the same number of errors after the 20th |
| Nested types up to depth 3, in each order | 1,248 programs | 0; 16 before the repair |
| Random nested types | 2,700 programs | 0; 192 of the first 1,200 before the repair |
| Position, type, kind of the unknown part, and use | the whole map | 0; 280 before the repair |
| Random wrong declarations | 8,000 programs | 0. In 2,947 declarations another error of the same one |
| Test files with random changes | 11,000, of them 2,000 of step 7 whose C was also run | 0. In 7 another error of the same declaration |
| Each doubtful or unknown value in each form and each use | 231,840 functions and 57,960 constants | 0. In 168 another error of the same function |
| Random wrong programs of ten functions, with doubtful names | 500 programs | 0. In 5 functions another error |
| The same without doubtful names | 500 programs | 0. In 13 functions another error |
| Random right programs with sanitizers | 900: 803 ran, 16 of these to a stop; 97 were rejected for a constant out of range | 0 |
| Random right programs without sanitizers | 900: 803 ran, 12 of these to a stop; 97 were rejected for a constant out of range | 0 |

**E. The `mut` of an argument** (a second independent run). After these repairs 8 seeds of 1,200 random programs, with their fixed programs, were run
by others. Seven had no difference. The eighth had one program: `let x: Result[S, S] = ok_or(Some(S.B(1.5)), mut d)`, where the
declaration of `S` has an error. This compiler had an extra E4021 at the `mut`. The repair was made on 2027-01-01 from 00:18 to 00:48, with two
checks of the source and no refusal.

Every head of a call was compared with 25 first arguments, 18 second ones and up to 14 expected types: 52,656 functions. 9,471 more had each kind of
`mut` in each place. Before the repair 361 of the first map had an extra error and 1,830 had another error of the same function. Now all of both maps are the same, also which
error is reported. There are two rules:

- If the expected type is unknown, `ok_or`, `Some`, `Ok` and `Err` check nothing about their arguments, not even a `mut`. What the first argument is does not
  matter: `ok_or(Some(d), mut d)` with all names right in it has no error either. An unknown name in it is still reported. `filled`,
  `select`, the `checked_` functions and all others do report the `mut`.
- A wrong or missing `mut` is asked for when it is the turn of its argument, after the argument that is typed before it. This compiler had asked for all of them
  first. 13.3 allows both. For the same reason `ok_or(d, zeroed())` without an expected type is now E4001 at `d`.

The map showed one more extra error: `select(true, "s", "s")` with an unknown expected type was E4001. `q17_…` in
`test/small_programs.txt` has both sides. Six wrong compilers, one for each part of the repair, are all seen by it: the marks first as before; a `mut` is wrong
with an unknown type; `filled` takes any `mut`; the strings; the `Option` asked for last; no error for a missing `mut`.

After it, with the closing tests again without a difference (`test/compile_edge.sh` has 450 programs now):

| What | Number | Differences |
| --- | --- | --- |
| Random wrong declarations | 6,000 programs | 0. In 2,328 declarations another error of the same one |
| Test files with random changes | 6,000 | 0 |
| Random wrong programs of ten functions, half with doubtful names | 2,000 programs | 0. In 7 functions another error |
| A quarter of the forms and uses of doubtful values, and half of those in constants | 57,960 functions, 28,980 constants | 0. In 42 another error |
| Random right programs with sanitizers | 300: 260 ran, 8 of these to a stop; 40 were rejected for a constant out of range | 0 |

## Known differences

Reduced, the one of the 24,000 random programs:

```text
let c2: V3 = zeroed()
struct S1 {
    x: [c1]i32
}
union V3 {
    A(S1)
}
let c1: [c2]zork = [c4]
let c4 = V3.A(1)
```

The official compiler reports E4001 at the `1`, this one does not. `c2`, `V3`, `S1` and `c1` are a circle, and `zork` is no
type. It is the same difference that step 6 left open. In 16 small variants the official compiler behaved as if a constant whose
written type has an unknown name needed neither its length nor its value: `S1` is finished first, and
`c4` is checked after it. The circle is still reported. `order.chi` would need one more walk for this. It is not repaired: both
compilers reject all such programs, and only a second error is missing.

## Findings about the specification and the official compiler

- 13.3 allows any one error of a function. This compiler checks all patterns of a `match` before the first arm, and
  the types of `ok_or` after both arguments, so it often reports another one than the official compiler.
- 14.15 asks that arms that leave to the same point share a label. This compiler does not do it, and up to 2,500 arms
  there is no difference in time.
- No official test has: a `break` out of a loop with a `defer` around the loop; a `return` in a block without a
  `defer` after an inner block that had one; a union at the limit of depth whose innermost one has no
  payload; `mut None` for an unknown type; an array of unknown length that needs `copy`. They are proposed:
  `ways_out_of_loops`, `q8_…` and `q9_…` in `test/small_programs.txt`.
- 6.10 says that a constant needs "any struct or union named in its initializer". In `S.A(1)` the official compiler does not count a struct
  `S`, and in `S{…}` it does not count a union.
- An expression whose required type has an unknown length gets no report at all in the official compiler. 13.3 can be read so, but no
  official test has it.
- The text decided every other question. 7.12, 8.6 and 10.8 could be written down in C as they stand.

- An `Option` or a `Result` of unknown size is treated in two ways, see "Independent checks and review", A. The specification says nothing about it.
- 3.6 and 3.19 together say that `U.B` after `defer` is a whole operand, so `U.B(1)` is no call there. The author had read
  3.2 only.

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

The table is from before the merge. After it, the machine was too busy for good times: 21 runs of each gave smallest times
of 91.6, 70.6 and 129.9 ms, in the same order. The peak memory is the same.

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
