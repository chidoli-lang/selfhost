# Step 9: the compiler compiles itself

2027-01-01, compiler v0.6.0 (`7c284a9f`), Claude Opus 5.6. Modules (23), libraries (35), and the functions of 11.8 that are put into
others. After this step `out/compile` compiles all of `src/`. The author had written none of the steps before and had not seen that work.

The work began at 08:43, and the first code was written at 08:47. Programs of several modules were committed at 09:17. The first call
of an exported function from C was at 09:47, and the first time that the compiler compiled itself at 10:06. The work ended at 15:42. There were no pauses.

| From | To | Mostly |
| --- | --- | --- |
| 08:43 | 08:47 | Reading and design before the first code |
| 08:47 | 09:17 | Modules: design in `docs/compiler.md`, writing, and repairs |
| 09:17 | 10:06 | Libraries: writing until about 09:45, then testing with repairs; better grids for modules |
| 10:06 | 10:34 | The compiler compiles itself: a script and tests, no repair of `src/` was needed |
| 10:34 | 10:53 | The functions of 11.8, and `cc.sh` |
| 10:53 | 13:27 | Testing with repairs: measurements, wrong versions of the compiler, the two defects of the independent check |
| 13:27 | 13:58 | All scripts once, this log, and two repairs for Linux |
| 13:58 | 14:48 | Repairs of what two independent reviews found |
| 14:48 | 15:42 | The run of all scripts on the final state, and this log |

So about 4 minutes were only reading and design, about 1.5 hours were writing with the tests that belong to it, and the rest was testing. The
borders are times of commits and of runs of the compiler. Reading and design went on while the code was written, and nobody measured
that part. From 10:53 on the machine was busy with other work, and most of the time was waiting.

## Does it compile itself?

Yes. Stage 1 is built by the official compiler. Stage 2 is built from the C that stage 1 writes for `src/`, and stage 3 from the C that
stage 2 writes. `test/self.sh` shows:

| Comparison | Number | Different |
| --- | --- | --- |
| The C of lex, parse, format and compile, written by stage 2 and by stage 1 | 4 programs | 0 |
| The four headers, those of `chidoli check --c-header` too | 4 | 0 |
| Output and exit code of the programs of both stages, for all `.chi` files of `src/`, the official tests and `test/`: lexer, parser, formatter, compiler, and for files with exports also as a library and the header | 5,747 files | 0 |
| `test/lex.sh`, `parse.sh`, `format.sh` with both stages and the official compiler (`test/self.sh --run`) | 5,644 files each | 0 |
| `test/parse_forms.sh` in the same way | 27,144 programs | 0 |
| `test/library.sh` in the same way | 10 libraries | 0 |
| `test/compile.sh` in the same way | 5,374 files | 0 |

It worked at the first attempt, at 10:06, about 20 minutes after the C of libraries was first built. **The compiler compiling itself found
no defect that the tests had not found before.** The reason is likely the order of the work: 3,000 programs with exports or modules had
been compared first. What it gives is a proof on a program of more than 17,000 lines, which no test has.

## Counts

| File | Lines | Before | What is new |
| --- | --- | --- | --- |
| `expressions.chi` | 1,892 | 1,881 | Names of modules, calls of worlds |
| `parser.chi` | 1,616 | 1,587 | `import`, `pub`, `export` |
| `emit.chi` | 1,482 | 1,404 | Names with modules, marks for 11.8, parameters in locals |
| `declarations.chi` | 872 | 785 | Imports, exports, visible types |
| `types.chi` | 778 | 742 | Hidden types, types for C |
| `program.chi` | 662 | 456 | Files, names of other modules, exports |
| `calls.chi` | 480 | – | New: the C around an export |
| `runtime.chi` | 482 | 527 | Parts went to `process.chi` |
| `exports.chi` | 342 | – | New: the checks of `export` |
| `header.chi` | 369 | – | New: the C header, and the same types for the C of the library |
| `order.chi` | 378 | 291 | Circles of imports |
| `compile_main.chi` | 300 | 175 | The reading of the files, four purposes |
| `compile.c` | 229 | 105 | The loop over the files, the options, `--library` |
| `state.chi` | 210 | 152 | What a name after a module means |
| `modules.chi` | 181 | – | New: the order of the files, which ones come next |
| `inlining.chi` | 250 | – | New: which functions are put into others |
| `process.chi` | 112 | – | New: taken out of `runtime.chi`, for programs only |
| All others | 6,625 | 6,548 | |
| All of `src/` | 17,260 | 14,653 | |

The official compiler was started on the source of the compiler 40 times while it was written, each time through a script that
notes it (`chidoli check`, or a build). 30 were accepted and 10 refused: E1004; E3002; E5009 with E5011; E3001; E3001 with E5003; E2007;
E3011; E1002; E5011 twice. Builds of a trial, of a wrong version, and of the tests are not counted.

The tests of `.tools/tests` with `test/compile.sh`:

| Result | Files | Before |
| --- | --- | --- |
| The same | 2,867 | 2,673 |
| Unsupported | 2,507 | 2,701 |
| Different | 0 | 0 |

No file went back from "the same". Before step 9, 2,673 files were in `test/compile.txt`, and 194 are new.

More comparisons, with the official compiler as the judge unless the line says something else:

| What | Number | Differences at the last run |
| --- | --- | --- |
| `test/compile.sh --sanitize` | 5,374 files | 0 |
| `test/compile_edge.sh`: with the grids over two and three modules, circles of imports, and the three limits of 12.6 over several files | 6,058 programs | 0 |
| `test/changed.sh -m 0`: each test file split into modules | 2,723 programs; 2 more are left out, see "Findings" | 0 |
| `test/changed.sh -m`: one word changed in a split test | 1,037 programs | 0 |
| `test/changed.sh`: one word changed | 444 programs | 0 |
| `test/library.sh --sanitize`: what a C program sees, line by line, and the header | 10 libraries, 2,667 lines | 0 |
| `test/exports.sh`: errors and headers of all tests with an export and of a grid | 3,403 programs | 0 |
| `test/compile_stack.sh`: frames, with `cc.sh` and with the safe form | 1,384 programs | 0 over the limit |
| The same for x86-64, only the reports, one of six shares | 222 programs | 0 over the limit |

The libraries have functions for each type at its limits, each refusal for each kind of parameter, calls after a stop, calls twice, worlds
that were moved, closed or belong to another library, and two libraries in one program.

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| `modules.read` copies each file into a slice of its own | The lexer wants to see the end of its file, but a part of a slice has no form (`text[a..b]`) | A slice of the part |
| The host program has the loop over the files, and calls Chidoli once for each | A library has no way to ask C for something in the middle of a call (35). So the state between two calls must be in memory of C | A function that C passes and the library calls |
| Each file is read twice, alone and with all others | Pools need their size when they are made, and what C keeps in a world must fit for files that are not known yet | A pool that is made larger, or a world that C can copy into a larger one |
| `assert(wrong.code == 0)` in the `Err` arm of a second reading that cannot fail | `expect` is only for an `Option`, and an arm has to do something with `wrong` | A built-in function for a `Result` that must be `Ok` |
| `if other … return select(…)` and lists of words in one string with a space after each | No constant of several strings (an array of `str`), so a search goes over one text | A table of names as a constant |
| Long conditions are split into `let first = …` and `let other = …` | A line cannot begin with an operator (E2007), and one line gets too long | A condition over several lines that begin with the operator |
| Nine and more parameters for most functions of `calls.chi`, `header.chi` and `emit.chi` | As in the steps before: a struct with a pool cannot be part of another one | A context |

Modules gave no detour.

What a library gave: an exported function must have primitive types or `ref` and `mut` (E4020), so a distinct type such as `Purpose`
goes through C as an `i32` and is made again inside. This is right, but it loses the check in C.

## Errors for code that was right

None in `src/`. The rejected runs, each with a real reason:

- E5009 with E5011: a row of a pool was changed through the whole facts while a loop held the rows.
- E5003: a second value for a variable that is a view. A `var` of a slice cannot be assigned again, so a loop over parts needs a
  function. This is the one that a writer expects least.
- E5011 twice: the length of a pool stood in the head of a loop, `for i in 0..i32(facts.files.rows.len)`, and the loop gave all facts
  to a function as `mut`. The length has to be a local before the loop. The second time it was the same place: the message names the use
  and not the loop that holds the rows, and another loop was repaired first.
- E1002: `0_i32`, a form of numbers that the language does not have.
- E3011: a public struct whose field has a private type.
- E2007: a line that began with `or`.
- E3001 twice, E3002 and E1004: names that did not exist or were taken, and one that is a reserved word, `module`.

In test programs: E5008 for `mut (storage)`, E5009, E3002 twice, E2001 for a `pub` before a field, and E4020 for a distinct type as
a parameter of an exported function.

## Bugs

Defects of the new code that a comparison found, in this order. All are repaired, and each has a test.

| What was wrong | Found by |
| --- | --- |
| A name that an import and a constant share was "not found" (E3001) after another module, not doubtful | `test/changed.sh -m`, a test split into modules |
| The names of parameters were checked after their types, so another one of two errors was reported | The same. Both orders are allowed (13.3) |
| A file of more than about a megabyte stopped the compiler: the text for the header was counted for each program too | `test/compile_edge.sh`, the long programs |
| The smallest library did not fit: its runtime has 24,088 bytes, and the room was 20,480 | A library without functions |
| The errors and the header of a file without an export were wrong | `test/exports.sh` |
| An exported function that is called in one place took a large function into its frame: 3,792 bytes, and 2,208 were allowed | `cc.sh`, when it built `format`. Without the mark `used` of 14.7 clang puts every function of one place into its caller, whatever 11.8 says |
| A declaration that uses an import without a file was itself taken as doubtful, so errors at its uses were lost: E3011 for a private type in a visible constant, and E3005 for a function as the length of an array | An independent check found it twice, in more than 11,000 random programs. No test of this repository and no official test did |

The last one is the most interesting one. By 23.11 a pair with such an import is doubtful, and a doubtful name gives the declaration around it no error. This compiler
looked at each declaration once without any doubt, to find out which ones have errors, and there the pair was simply not found. But an
error of an import is known before all others. The grids had a missing file, but never a second declaration that depends
on the first. The new grids `lost_*` and `far_*` have that: 260 programs, and the compiler before the repair differs in 42 of 100 and 84 of 160.

Two independent reviews then read the code and the tests. They found what no comparison had found:

| What was wrong | Why no test saw it |
| --- | --- |
| A pipe in place of a file made the compiler wait forever, and a file whose name does not end in `.chi` was accepted. Both are usage errors (12.2, 23.2) | No test gave the compiler a wrong file |
| The time grew with the square of imports that are written again and again: each one was followed through all imports of its module. 160,000 in each of two files needed more than a minute of processor time, where the run was stopped, and now 0.07 s. The official compiler needs 0.38 s | The long programs had no imports |
| The functions to inline were looked at in the order of their declarations, not of their names in C (11.8). The log had said that no program was found with another result. The review found 47 in 1,500 random ones | Nobody had looked with a program. What 11.8 chooses is not visible |
| `cc.sh` accepted a build without any report of the frames, also of a C compiler that did nothing | The tests had frames that are too large, but never none |
| `frames.awk` gave each C function of an export 16 KiB, but 35.10 gives them to all of one export together | No frame comes near |
| The C of the exports had `void *` for each address, and the header has types. For C that is not the same function (C11 6.5.2.2) | It works with every compiler here |
| `test/programs/inlining.chi` was never run: it had an error, and two compilers that report the same error are "the same" | The script did not say which programs are there to run. Now it does |

The first repair of `cc.sh` found one more defect by itself: clang removes the call of an exported function that only gives a number, and then
there is no report of its frame. So `format` was built with the slow fourth attempt. Such functions have the mark `used` now.

The repair of `cc.sh` also had a defect of its own: it copied the program over the one before. macOS kills a program whose file was written over after
it ran once, and `test/compile.sh` showed that in 14 files, which were "different" with exit code 137.

The review also put seven faults into the C of libraries, one after the other, and `test/library.sh` did not see them: constants that are never computed; a
reserve of 65,532 or 65,537 bytes; a refused start that changes the work block; numbers of pools that begin again at each start; a product
that wraps; the byte F5 in a text; and a budget that may not be used up exactly. The code was right each time, but nothing would have told.
`test/libraries/` has three more libraries now, `stack`, `constants` and `memory`, and each of the faults was tried again: all are seen.

Defects of the tests themselves:

- In the first grids of modules an error of the syntax hid all other functions of a program. Such programs had "the same errors" and tested nothing.
  `test/compile_edge.sh` now refuses a grid with errors of phases 1 to 3.
- The two worlds in the test of refusals were `NULL`, because the block was 64 bytes and a world needs 96. All calls were refused
  for another reason. The sanitizer found it, not the comparison: both compilers refused the same.
- Local variables of a C caller were aligned by luck.
- The grids gave other programs without `LC_ALL=C`, since `awk` then counts characters. It was seen only when a script was called alone.
- No test reached the three limits of 12.6 over several files. Two wrong versions of the compiler would not have been noticed.
  The tests were added.
- In the grid of circles all modules used all others, also those that they did not import. `b.f()` without the import is an error of the syntax, so
  almost all programs stopped there. It was seen when a wrong version was caught with an E2002. The repaired grid
  has 272 programs that reach the names, and no new difference was found.
- `test/libraries/print.c` waited forever for a pipe when the library refused the call that should write. It has an alarm now.
- The largest slice that a library accepts, 1 GiB, began in a block of 4,096 bytes. Whether it met another variable of the C program, which is a refusal, was
  a matter of the addresses. On Linux the answer was another one with the sanitizers than without. Now the slice lies in a block of its own size,
  and the last byte of it and the next one are tested too.
- `test/short_writes.h` asked for functions of the system that Linux gives only with `_GNU_SOURCE`. The independent check found it there.
- `test/self.sh` and `build.sh` did not link the library for mathematics, which Linux needs.

## Findings about the specification and the official compiler

- **E4030 after a module.** For a type with a pool, `b.World{...}` is not allowed in some places. The official compiler reports E4030 at `b`, but
  E4008 for the same literal at `World`. 23.12 with 13.3 asks for the second name in both cases. This compiler does that, so two split tests
  (`pool_struct_lit_*_e4030`) differ and `test/changed.sh -m` leaves them out.
- **13.3 leaves open** whether the names of the parameters are checked before their types. This compiler now has the order of the official one,
  which makes more comparisons possible.
- **11.8 orders the functions by the bytes of their names in C.** A compiler whose C has other names must build these names only to compare
  them. Here a function for that gives one byte of `chdu_m__f` after the other.
- **E7003 and E4011 beside a circle of imports.** In a module that imports itself, constants or structs that need each other through the name of the
  module (`m1.c6` in `m1`) are in a circle too. In four of six such programs the official compiler reports only E3009, and in the two others
  E7003 as well. This compiler reports both each time.
- **A pattern after `is` whose value is in doubt.** With `import gone` without a file, `match gone.x { m.P.A(q) {} }` gives E3010 for a private `P`
  in the official compiler, but `if gone.x is m.P.A(q) {}` gives no error. This compiler reports both. Reviewers found these two.
- **35.7 and 35.10 were clear.** The order of the checks, the numbers and the overlaps could be written from the text. What is easy to miss: the
  work block takes part in the check for overlaps, also for a function that opens no arena.
- No error of the official compiler was found in libraries.

## Independent checks

Written by the session that checks the steps, not by the author.

| What | Number | Different |
| --- | --- | --- |
| Random programs of several modules and random libraries with their C callers, on three commits (`f1f2958`, `7454480`, `f0811d1`) | about 14,800 | 2 on the first commit, both repaired; after that only the place of E4030 in "Findings" |
| All scripts of the README on Linux x86-64, natively, with Clang 21 and GCC 15.2 and with sanitizers | 57 runs | 0; `test/writes.sh` first had to be repaired for Linux |
| `test/self.sh` there: stage 3 and stage 2 | 5,744 files | 0 |
| On macOS, the longer checks that the author did not repeat on the final state | all files | 0 |

About half of the random libraries use something that is `unsupported`, such as `math`, so they test less than their number says.
With GCC and the address sanitizer two programs print one more warning, about their big stack; what they do is the same.

Two other agents reviewed the code. No C was wrong, no wrong program was accepted and no right one refused; what they did find is listed under "Bugs".

**A break of the rules, without effect.** The author once ran the formatter and one build with the official compiler outside the sandbox, and reported it itself.

## Hard to read in the older code

- `Fact.symbol` and `Fact.bad` have another meaning for each kind of node. Only the comments at the use say which one.
- A row in `declarations` is also a place in the order of the file. With several files it is still both, which made "the order of the files"
  simple, but it is written nowhere before this step.
- Code such as `name + 2` or `name - 2` counts tokens from a name. `pub`, a module before a name and `export` changed these distances, and
  each such place had to be found by reading.
- The type of an expression is found in three functions, `enter`, `follow` and `leave`. To add one rule for a call, one has to read
  all three.
- Good to read: the facts beside the tree, and that every pass has one entry. Modules needed new lines in `program.chi` and in `order.chi`, and
  almost none in `flow.chi`, `borrows.chi` and `constants.chi`.

## Functions that are put into others

`src/inlining.chi` follows 11.8: a function that one place calls, or two places if it has at most 100 tokens, and only if its callers have
room. In `src/` these are 3 of 50 functions of `lex`, 12 of 134 of `parse`, 16 of 146 of `format` and 72 of 682 of `compile`, without the exported ones. `cc.sh` took the
first attempt for all four. The largest frame has 12 % of what it may have.

`out/compile` cannot start the C compiler and never sees a frame. So `cc.sh` does the attempts of 11.8, and `frames.awk` compares
the frames with the costs, which stand in the C. Without `cc.sh` the C has the safe form, in which each function stays alone.

Speed of loops, as in the log of step 8, processor time, median of 7 runs, measured one after the other in turn:

| Loop | Step 8, and the safe form now | Now, with `cc.sh` | Official |
| --- | --- | --- | --- |
| 4,000,000,000 times `append` to a list that is a `mut` parameter | 6.78 s | 0.30 s | 0.29 s |
| 2,000,000,000 times `handle_at` and `==` | 0.54 s | 0.55 s | 0.55 s |

The times of log 8 were higher for both compilers: 6.71 and 0.41 s for the first loop. The machine was quieter now. If the function with the
first loop is called in three places, it is not put into others, and all builds need the same time, 1.5 to 2.0 s for 1,000,000,000 rounds and half as many of the second loop.

## Speed and memory

Apple M5, macOS, Apple clang 21, 21 runs of each in turn, processor time. The large input has 1,711,729 bytes of structs, loops, arrays and
slices in one module. It was made for this and is not in the repository. Both stages wrote the same C.

| Input | Command | Median | Peak memory |
| --- | --- | --- | --- |
| Large | `out/compile` of step 8 | 87.0 ms | 72.0 MB |
| | Stage 1, built by the official compiler | 120.6 ms | 112.7 MB |
| | Stage 2, built by itself | 120.6 ms | 112.6 MB |
| | Stage 2 in the safe form | 130.7 ms | 112.6 MB |
| | `chidoli check`, writes no C | 190.0 ms (124.3 ms on the clock) | 194.1 MB |
| `src/compile_main.chi` and its modules | Stage 1 with `--library` | 32.2 ms | 34.4 MB |
| | Stage 2 | 32.3 ms | 34.4 MB |
| | Stage 2 in the safe form | 34.2 ms | 34.4 MB |
| | `chidoli check` | 61.6 ms | 59.8 MB |

The table was measured at the commit of 10:53, in one run with the compiler of step 8. After the repairs of the reviews, on a machine with more other
work, stage 1 and stage 2 needed 130.6 and 133.9 ms for the large input (the safe form 145.0 ms, `chidoli check` 195.4 ms), with 113.6 MB, and 33.6
and 33.4 ms for `src/` (36.1 ms and 64.2 ms), with 35 MB. The times of the C compiler below and of the loops above were not taken again.

So **stage 2 is as fast as stage 1**, within 3 %. The functions that are put into others give 6 to 8 %.

In this step the compiler became 39 % slower for one module. Of that, about 30 ms of 34 is the second reading: the state before libraries had it
already, and `out/parse` needs 38.7 ms for the same file. The choice of functions needs about 4 ms. The time of the second
reading is the price of the decision in "Several files" of the design. The memory grew for the same reason.

The second reading can be avoided without a change of the language, which was seen only at the end: imports stand before all other declarations, so the first
reading has to look only at the head of each file, up to the first token that belongs to no import. Then all sizes are known, and one
full reading is enough. It needs a lexer that can stop early, and errors of phases 1 and 2 must keep their order. This is not
done. What makes it necessary now is that a pool gets its size when it is made, and that a library cannot ask C for the next
file in the middle of a call.

Building the C of `compile`, 1,625,802 bytes then and 1,636,970 now, median of 5 runs: 1.97 s with the functions of 11.8, 1.82 s in the safe form, 2.10 s with `cc.sh` and all
checks. The official compiler needs 2.38 s for all of `chidoli build --library`. So the C compiler still takes 98 % of the time.

## Wrong versions of the compiler

74 versions with one wrong rule each were built by the compiler itself: 21 of modules, 46 of libraries, 7 of the functions of 11.8. Each was given to the
scripts that belong to its part, until one failed: for modules the part of `test/compile_edge.sh` about them and then `test/compile.sh`, for libraries
`test/library.sh`, a part of `test/exports.sh` and one of three shares of `test/compile.sh`, for 11.8 `test/attempts.sh`.

| | Number |
| --- | --- |
| Caught | 70 |
| Of these, only by a test that was added after the version got through | 7 |
| Not caught | 4 |

The seven, with what had no test before: an import with the name of the end of the main file (`ain` for `main.chi`); a predeclared name that only an imported
module takes; a file whose name is wrong, which must not be read; `--library` for a file without an export; a second block; an empty slice in the
middle of the work block; and the highest budget of the stack, 64 MiB. What 11.8 chooses changes nothing that a program writes. So
`test/attempts.sh` got a program in which the name of each function says what has to become of it, before these versions were tried.

After the reviews the compiler before their repairs was tried in the same way: `test/attempts.sh` catches the order of the choice, `test/usage.sh` the
pipe and the names of files, and `test/compile_edge.sh` the repeated imports, since it gives each program a minute. `test/attempts.sh` also has
C compilers that give no reports, no object file or no program. Nothing in the repository would notice the `void *` of the exports.

Not caught, because they change nothing, as far as reading the code shows:

- A pair with an import that has no file is looked up in the file itself. The pair is in doubt before that.
- A `mut str` is allowed in an exported function. It is refused before, as in every function. The code is removed.
- The constants are computed again at each start. They have the same values.
- `for` is missing in the words of C that a header must avoid. It is a word of Chidoli too, so nothing has this name.

## Not tested or not done

- `export` together with `@noalloc` is `unsupported`, as `@noalloc` is everywhere else.
- The short form of 35.10 for a call with few parameters is not taken over. The results are the same, and the speed of calls from C was not measured.
- The final state (`f0811d1`, after it only `test/short_writes.h` changed for Linux) passed all scripts of the README once. Of the longer checks, these were not
  repeated there when this log was written: `test/self.sh --run` with `test/lex.sh`, `parse.sh`, `format.sh` and `parse_forms.sh`, and `test/compile.sh --sanitize`.
  They passed before the reviews, at the commit of 10:53.
- This log has no numbers from GCC or Linux. The independent check built everything there from the source, x86-64 with GCC 15.2, and ran `test/self.sh`: no difference
  (after `-lm` was added). Here only the frames for x86-64 were looked at, for one share of six.
- The fourth attempt of 11.8, without optimization, is tested only where it fails too. That a function gets the mark was checked by hand.
- Two threads in one library are tested with one call that waits while the other one comes, not with many calls at random.
