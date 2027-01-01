# Step 10: judgement of the second goal

2027-01-01. It judges steps [5](5-first-programs.md), [6](6-structs-and-borrows.md), [7](7-unions-and-match.md),
[8](8-arenas-and-pools.md), [v0.6.0](8b-version-0.6.0.md), [9](9-compiles-itself.md) and [9b](9b-one-reading.md). It was
written by an agent of the same model that did them, which took part in none. What follows for the language is a proposal; the
maintainer decides.

"Logs" means that a number is from there. "Counted" means that it was counted now, in `src/` at commit `8aa3d98`, with the
scripts in [10-counts/](10-counts). The official tests were counted with `test/compile.sh` in eight shares, added up, and the
programs of the appendices with `out/compile --check`.

## In short

- **AI agents can write a compiler in Chidoli that compiles itself.** In all 5,407 official tests of v0.6.0 no result is
  different: 2,883 are the same, and 2,524 use something that it does not know.
- **It is a compiler for its own source, not for the language.** Of the eleven programs in the appendices of the specification
  it takes one.
- **Writing was quick, and testing was the work.** About 29 hours lie between the commits of the design and of step 9b. The
  official tests found only 14 of the 53 numbered bugs.
- **The rules for exclusive access found no defect in it, and mostly refused right code.** They gave 21 of 51
  reports. Most repairs were one `let`. The checks at run time did help, at least five times.
- **One detour is proposed for the language**: a plain value that is read beside a `mut` of the same place.
- **It is fast enough for what it does.** It checks and writes C in 34 to 56 % of the processor time, and with 37 to
  53 % of the peak memory, that `chidoli check` needs to check. Half of the language is missing in it.
- **A new agent could change it at once.** One that had never seen it added `@noalloc` without a refused run or a known defect.

## What was measured

From the logs, but for the lines, which are counted at the commit of each step.

| | 5 | 6 | 7 | 8 | v0.6.0 | 9 | 9b |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Lines of Chidoli in `src/` | 7,418 | 11,185 | 12,652 | 14,035 | 14,285 | 16,768 | 16,823 |
| Lines of C in `src/` | 368 | 368 | 368 | 368 | 368 | 492 | 510 |
| Runs of the compiler on `src/` | 5 | 34 | 48 | 24 | 21 | 40 | 9 |
| Of these refused | 4 | 18 | 9 | 2 | 2 | 10 | 1 |
| More runs for later repairs, refused | – | 23, 1 | 9, 0, part of the 48 | 6, 0 | – | – | – |
| Official tests: the same | 1,024 | 1,612 | 2,113 | 2,525 | 2,673 | 2,867 | 2,867 |
| Official tests: unsupported | 4,129 | 3,541 | 3,040 | 2,628 | 2,701 | 2,507 | 2,507 |
| Different, first full run | not given | 35 | 3 | 1 | 35 | not given | not given |
| Different at the end | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Numbered bugs of the first version | 6 | 14 | 15 | 6 | 3 | 7 | 2 |
| Of these found by the official tests | 1 | 7 | 4 | 1 | 1 | 0 | 0 |
| Findings of reviews and independent checks | 7 | 2, and 30 programs | 5 | 8 | none in `src/` | 7 | none in `src/` |
| Time | not given | not given | 1 h 50 min, then merge and repairs | 4 h 3 min + 28 min | 1 h 57 min + 8 min | about 7 h, much of it waiting | 56 min |
| Large file, `out/compile` | 185 ms | 140 ms | 62.6 ms | 91.4 ms | 86.9 ms | 120.6 ms | 98.8 ms |
| The same file, `chidoli check` | 305 ms | 180 ms | 130.2 ms | 204.9 ms | not given | 190.0 ms | 196.0 ms |
| Peak memory, `out/compile` | 184 MB | 270 MB | 65.3 MB | 88.6 MB | 78.4 MB | 112.7 MB | 78.5 MB |

- The large files are not the same in each step, and the machine was often busy. Compare the two rows of times within a
  column, not along a row.
- "Numbered" means what the author listed as a bug of the new code. Bug 11 of step 7, which the official tests and another
  comparison found, is not in the 4. A finding of a review can be a missing test too. In step 8 they are A to H of the log,
  without I, "small things".
- The tests of v0.5.0 are 5,153 and those of v0.6.0 were 5,374. The 5,407 above are those of the accepted v0.6.0.

The tests were tested with wrong versions of the compiler, built on purpose: 92 in step 8, 42 for v0.6.0, 74 in step 9. One,
four and four were not noticed; by the logs these change no result. In steps 6, 7, 8 and 9 some were noticed only by tests
added later: 14 in step 8 and 7 in step 9. Three of step 7 were still seen by no test at its end.

## Were the difficulties those of the language, its messages or the task?

All reports on `src/` that the logs name, without the six runs with only E3006. Where a log gives a code and no number, it
counts once, so 51 is the least:

| Kind | Codes | Reports |
| --- | --- | --- |
| Exclusive access and held rows | E5009: 14, E5011: 7 | 21 |
| Names | E3002: 8, E1004: 5, E3001: 2, E3005, E3011 | 17 |
| Types and results | E4001: 4, E4007, E4008, E4017, E4039 | 8 |
| Others | E2007: 2, E1002; E4020: a struct with a pool as a field; E5003: a second value for a view | 5 |

**The language: a steady small cost, no wall.** Names are a third, mostly names that were taken already. No rule stopped a
step.

**The safety rules at compile time.** None of the 21 reports is described as a defect.

- **E5009, 14 times**: 4 and 1 in step 6, 2 in step 7, 6 in step 8, 1 in step 9. In 13 of them a field was read in the
  statement that passes the whole as `mut`. The value was read before the call could change anything.
- **E5011, 7 times**: 3 in step 5, 1 in step 7, 3 in step 9. Most had `0..rows.len` as the range of a loop that gives the
  whole to a function. Step 5 calls them errors for right code; step 9 says that they had "a real reason". Both are right: the
  rule was broken, and no bug was prevented that anybody could name.

This is no proof that the rules are useless. Nobody counted what an author avoids who knows them, and `src/` hardly tests what
they are for: it never removes a row (counted: no `get`, `set` or `remove`) and has almost no lifetimes.

**The checks at run time found at least five bugs** of the 53: an overflow in step 5, `None` as a place and `None` in a
constant in step 7, an index for `break` in v0.6.0, and a wrong size for the text of the header in step 9. Each was a stop,
not a wrong result. Two compile errors of step 5 were slips too: an `i32` for an `i64`, and a result that nobody used.

**The messages: good, with one exception.** The help of E5009 says exactly what to do. Step 9 repaired the wrong loop first,
because E5011 names the use and not the loop that holds the rows.

**The task: mostly.** Many bugs were wrong knowledge of a rule of the specification, often which second error follows from a
first one, or "a case that was not thought of" (log 6). Many others were in writing C or in the sizes of tables. The dangerous
ones, by kind, with those that reviews found:

- a wrong program accepted: step 5; a wrong result: steps 5 (a float literal became 0) and 6 (a constant stayed zero);
- a right program refused: step 8; a right program that crashed: step 5; C that did not build: steps 5, 6 and 8;
- the compiler stopped or had no room: steps 5, 7, v0.6.0, and 9 (files over about 1 MB, the smallest library).

**The tests were the weak point, again.** Every large log lists tests that tested nothing: an early error hid all later ones,
or both compilers refused for a reason that nobody meant. "The same" is not enough; someone must look at what is the same.

## The detours

Of steps 5 to 9b, by group. The first three are what section 37 of v0.6.0 removed. "Now" is counted by
`log/10-counts/counts.sh`, "step 8" by the same script with `374f421`.

| Detour | Reason | Step 8 | Now |
| --- | --- | --- | --- |
| *v0.6.0:* A `let` that nobody reads | A result must be used | 78 | 1; 66 `drop`, 15 `f(x)?` alone |
| *v0.6.0:* A `Result` whose value means nothing | No `Result[E]` | 7 functions | 0; 7 have `Result[E]` |
| *v0.6.0:* A `match` where one case matters | No `is` | 15 `match`, 6 empty arms | 8 `match`, 3 empty arms; 9 `is` |
| *No row:* Lines with `nothing`, which is -1 | `Option` is long to ask, and in a node it costs 4 MB and 2 to 5 % of the time (log v0.6.0) | 322 | 377 |
| *No row:* `if x == nothing {` | No way to leave early with the payload | 35 | 38 |
| *No row:* Loops until `nothing` | `is` is not for loops | 52 | 54 |
| *Tables:* Functions with 8 parameters or more | A struct holds no reference, no slice and no struct with pools | 27 of 609 | 41 of 731, at most 10 |
| *Tables:* Lines with a parameter that is a row of some table, all `i32` | No index type for one pool; a handle has 8 bytes and a check | 183 | 218 |
| *Tables:* Fields that link rows by hand | No list in a row of a pool | 19 | 23 |
| *Tables:* Places that fill in a struct with pools | A function cannot return one | 12 | 16 |
| *Tables:* Sizes of a struct written as a number, `(20 + 12)` | No size of a type | 11 | 12 |
| *Access:* A `let` that only E5009 asks for | Decided for the whole statement | not counted | 59 or more |
| *Access:* A `let` for a length before a loop | E5011 | not counted | 6 or more |
| *Values:* Constants of a distinct number type | A union has no `==` and no number | 210 in 11 types | 229 in 14 types; 1 union |
| *Values:* Blocks that only write one text | No table of strings, no `str` as a result | not run | 175 |
| *Values:* Lists of words in one string | The same | not counted | 4 places |
| *Files:* A file or its head copied to a slice of its own | A part of a slice has no form | – | 2 |
| *Files:* The loop over the files is in C | A library cannot ask C in the middle of a call | – | 1 |
| *Files:* Each file read twice | A pool has one size for good | – | 0, removed in 9b |

**The one unread `let` is new.** `id` in `declarations.chi`, line 375, had a reader until v0.6.0. Nothing reports that it has
none now. Not in the table, since no script finds them: `if` for `select`, walks for recursion, conditions split because of
E2007.

**How the 59 and the 6 were counted.** `inline.sh` takes each `let` that is used once and has nothing but other `let`s between
it and its use. It puts the value into the place of its use and asks the official compiler. `src/` has 1,250 `let`; 279 are of
this kind. 214 are accepted without the `let`, so those are style. 59 give E5009:

- 50 have a `mut` in the value too, as in `link(mut tree, mut list, parse_block(tokens, mut tree)?)`; 40 are in the parser. Here
  the rule asks for what one should write anyway.
- 9 only read, as in `want(mut facts, part, facts.fields.rows[i].kind)`.

Lets that are used twice, or stand further away, are not in it. So both numbers are lower bounds.

## Which detours would another kind of program need too?

Chidoli is made for real-time processing. The samples in the appendices of the specification are the evidence: games, a
renderer, a matching engine and others. None is for audio or for a robot, so nothing is known about those.

| Detour | In the samples | Result |
| --- | --- | --- |
| A `let` for a plain value, for E5009 | 5, in F (`h`), H (`step`), the main of J (`place`), N (`under`, `v`); one more in D has a `mut` in the value. 16 `let` were tried with `inline.sh` on the programs copied out of the appendices, 6 refused | **Proposed** |
| Asking for one case of a union | H three times: what counts a nest, what asks for a wall, what starts an enemy | Watch. It was decided for `Option` only ([#1307](https://github.com/chidoli-lang/chidoli/issues/1307)), since `match` finds a new case |
| The literal of a struct with pools once more | `game.World` twice in the main of J and twice in L | Watch |
| Many parameters | `send` in K has 6; four others have 5 | Watch. A world in a world is [#1401](https://github.com/chidoli-lang/chidoli/issues/1401), a table in a struct [#1355](https://github.com/chidoli-lang/chidoli/issues/1355) |
| Leaving early, `is` with a condition, loops with `is` | `Option` in D, H and J; payload names that nobody reads in C, D, I, K and L | Already on trial, [#1427](https://github.com/chidoli-lang/chidoli/issues/1427) |
| A part of a slice as an argument | N works with offsets, which is no copy | Watch |
| Numbered constants, `i32` rows, tables of strings, sizes of types, asking C in the middle of a call, pools that grow | None found | Not proposed. A compiler needs them |

### Proposal: a plain value beside a `mut`

Today `drop remove(mut pool, handle_at(pool, at))` is E5009 (sample F, where the `let` is forced), though the value is
complete before `remove` begins. The same holds for `restore(mut world, saves, (world.frame - back) % max)` in J. The proposal
is to allow such a read if the **parameter** that gets it has no mode and no view as its type, so it gets a copy, and if
nothing else in the statement changes the place before the call. The order of the arguments is fixed already (6.17, 6.21). For
a `ref` parameter it stays E5009, since that one would see the change. What 8.7 says of `move` stays as it is.

**For it:** it was the most frequent report in this experiment, 13 times on right code. It is in four samples. The first
judgement had it under "watch", because it was not counted.

**Against it:** the repair is one line, and the help names it. Today the text of the statement alone decides. Then the modes
of the called function would decide too, and a call does not show a `ref`: `hit(mut p, p.armor)` looks the same for `by: i64`
and `by: ref i64`. Changing one into the other would break callers. In `src/` at least 9 lines would go, not 59. So it is a
comfort, and it must not cost any safety. If the conditions cannot be checked simply, it should be left as it is.

Registered already, not proposed again: [#1396](https://github.com/chidoli-lang/chidoli/issues/1396) to
[#1400](https://github.com/chidoli-lang/chidoli/issues/1400), on errors of the official compiler, gaps of the specification
and forms around an `Option`.

## Is it fast enough?

Measured on an idle Linux machine (x86-64), after the change at the end of this file: medians of 15 runs in random order,
processor time and peak memory. The fastest run was within 5 % of the median (`chidoli check`: within 11 %).

| Input | `out/compile`, built by the official compiler | `out/compile`, built by itself | `out/compile --check` | `chidoli check` |
| --- | --- | --- | --- | --- |
| One module of 2.1 MB, 90,014 lines | 113 ms, 73 MB | 112 ms, 73 MB | 83 ms, 62 MB | 201 ms, 138 MB |
| 201 modules of the same size together | 123 ms, 73 MB | 123 ms, 73 MB | 92 ms, 62 MB | 363 ms, 196 MB |
| `src/compile_main.chi` and its modules | 29 ms, 23 MB | 28 ms, 23 MB | 22 ms, 20 MB | 78 ms, 51 MB |

The first two columns contain writing the C, the last two do not. `chidoli check` uses several threads, so its elapsed time is
shorter: 155, 212 and 46 ms, still longer than that of the others. With the C compiler, `cc.sh` needs 3.9 s for the
last row, and all of `chidoli build` 4.3 s.

The two do not do the same work: this compiler knows less of the language, and prints no help texts. So this shows that programs in
Chidoli can be fast enough for a compiler, not that one design is better.

What the logs say:

- The C compiler takes 98 % of the time of a build (step 9). So the speed of this part decides little for a user.
- Speed was lost twice by design, not by the language, and repaired each time: tables for the worst case in step 6 (283 MB,
  then 65), and the second reading in step 9 (39 % slower, of which about three quarters came back).
- The programs that come out are about as fast, but it does not leave out proved checks (section 30). In step 9 one loop that
  appends took 0.30 s, and 0.29 s with the official compiler.

## What this does not show

- **One model did everything**: authors, reviewers, independent checkers and this judgement. They can share a blind spot.
- **The official compiler was always there.** "Is it right?" was a question to a program. 39 of 53 bugs were found beyond the
  official tests, nearly all by comparing. Without it, the authors would have had the specification and no answer.
- **Half of the language is missing**: generic functions, maps, lanes, columns, resources, external functions, attempts,
  saves, `@noalloc` (added by the change at the end), the clock. 2,524 official tests stop there. Lanes are the most frequent reason (702 files, added up from
  the lists that the eight shares of `test/compile.sh` print), and lanes are what real-time programs are made fast with.
- **The cost is known only in part.** No log gives tokens or money, and those of steps 5 and 6 give no time. Times of the
  others contain waiting.
- **Reading was not measured** in these steps as it was in the first goal. The logs list places that are hard to read. In
  steps 5 to 9 one kind comes back: a field such as `Fact.symbol` or `Fact.bad` whose meaning depends on the kind of the node.
- **The logs were written by the authors.** Here only the lines, the detours and the official tests were counted again.

## What would have to be true before it could take the place of the official compiler?

The maintainer has decided that the compiler in Go stays the official one, and that the question is looked at again much
later. So this is only what is known now. The first four rows are from the end of [the
design](../docs/design.md#the-judgement-after-step-3), the last two are added here:

| Condition | Known now |
| --- | --- |
| The first compiler can be built without an older one | Open. Its C is 1.6 MB and could be stored, and stages 2 and 3 are the same bytes (step 9). But today `src/` is built first by the official compiler, and nobody has tried a build from stored C |
| Equal results on all tests | No. 2,883 of 5,407 are the same, 0 are different, 2,524 are unsupported |
| The limits on compile time | Likely for checking and writing C. Not known for the missing half. `cc.sh` may need up to four attempts of the C compiler, as the official one does |
| A language that changes seldom | No. One version came in the middle of this experiment, and more are planned. v0.6.0 cost about two hours here, and what is new would have to be written twice |
| All that the command does | No. It has no interpreter, no `build` of its own (a script runs the C compiler), and the formatter is a program of its own |
| Trust in the result without a second compiler | No. Each step had bugs that only a comparison showed. If one of the two went away, so would this test |

## A change by readers

After step 9b, an agent that had never seen the program added the mark `@noalloc` (29): a marked function that reaches an arena
or another source of memory, itself or through its calls, is an error. All other numbers in this file are from before, but for the speed.

| Measure | Result |
| --- | --- |
| The change | 117 lines more and 24 less in `src/`, of these 81 in a new file, `memory.chi` |
| Runs of the official compiler on `src/` until accepted | 8, all of one build of the four programs; none refused |
| Official tests | 2,960 the same, 2,447 unsupported, 0 different. Before: 2,883 and 2,524 |
| Defects in `src/` | None known: a review, about 6,600 programs of an independent checker and all scripts on Linux found none |
| Defects in the tests | 6, found by the author, and 4, found by the review. In one, functions with the names `f32` and `f64` gave an earlier error, and hid what was tested |
| Time | 1 minute to find the places, 4 until the first build, 4 until the official tests for the mark were the same, 13 until its own tests were written. Then it waited for the long run of all tests |

**What helped**: the design document, one function that reports all errors of a phase, and a graph of all calls that was there already.

**What was hard to read**: long lists of parameters; nodes that are not in the order of the text, so the first error is not that of the
first node; and that the flow is followed only up to its first error, so the new one must be asked for after it.

It is one small change, by the same model that wrote the program. It does not show what a large one would cost, or how people read it.
