# Step 11: version 0.6.1, lists and slices as fields

2027-01-02, compiler v0.6.1 (`ef745685`, **implemented and reviewed, not accepted yet**), Claude Opus 5.6. Section 38 of the
specification: a list or a slice may be a field of a struct. It came into the language because of a
detour in this program. The compiler learned it, `src/` uses it, and this log counts what that changed. The author had written none
of the steps before and had not seen that work.

Start 06:53, first code about 07:00, end 11:49 (JST), no pauses. The split of the working time was not measured. These are the blocks between notes and commits; writing and
testing took turns in each of them:

| Block | Time | Mostly |
| --- | --- | --- |
| Reading and design, before the first code | 7 min | Reading |
| The settled texts and the inlining | 6 min | Writing |
| Section 38, and then 13.3 and 17.2 | 51 min | Writing, and grids with their repairs |
| The grid of built-in functions, and the design of the change of `src/` | 14 min | Testing, design |
| `src/` with lists and slices | 16 min | Writing with scripts |
| Small programs, documents, wrong versions | 37 min | Testing, writing |
| Speed and memory, the log, and the run over everything, twice, and the repair of what the independent check found | the rest | Testing; most of it was waiting |

## The detours before and after

"Before" is `src/` at commit `ef570c0`, "after" is `src/` now. Both are counted with [`10-counts/counts.sh`](10-counts/counts.sh), which
got new lines for lists, `source` and `used`. The names are those of [step 10](10-judgement.md#the-detours).

| Detour | Before | After | What happened |
| --- | --- | --- | --- |
| Pools that nobody uses as pools: fields that are one | 23 | 0 | 20 lists and 5 slices now, with the list for the text and the source, which are new. No handle was ever kept, no row ever removed |
| `drop insert(…)` and every other `drop` | 66 | 33 | The 33 `insert` are `append` now, which gives nothing. The other 33 `drop` are of other calls |
| `+ 12` for a slot in the size of a table | 12 | 0 | The sizes of the rows are still written as numbers, and still unchecked |
| Functions with 8 parameters or more | 41 of 736 | 2 of 742 | See below |
| Parameters in all | 2,686 | 2,217 | 469 fewer, from 3.6 to 3.0 for each function |
| `tokens` beside `tree` in a head | 238 | 1 | The tokens are in the tree |
| `source` beside `tree` in a head | 178 | 58 | So is the source. The 58 have no tree |
| `out` and `used` in a head | 132 | 0 | One `out`, a list. 1,785 calls lost `mut used` |
| A `let` for a length before a loop, for E5011 | 6 | 0 | A list has no held rows (8.8), so `for i in 0..facts.fields.len` may give `facts` to a function |
| A `let` that only E5009 asks for | 59 | 61 | **Not better.** See below |
| Places that fill in a struct with tables | 16 | 11 | The struct of the tokens is gone. A function still cannot return such a struct |
| A loop that fills a table at its start | 4 | 1 | `alloc_filled` and `alloc_zeroed` do it, but for the table of pairs, see below |
| A row of a table as an `i32` parameter | 219 | 217 | Not touched: a list has no type for its index either |
| Fields that link rows by hand | 23 | 23 | Not touched: a list may be a field, but not of a row in another list |
| Lines with `nothing`, which is -1 | 382 | 379 | Not touched |
| A file or its head copied to a slice of its own | 2 | 2, and one more | See "What got worse" |

So section 38 removed the detour that it was made for completely: a growing table is a list now, and is written as one.
It did not touch the links, the rows without a type and the `let` for E5009, which are more lines.

**Most of the gain is one step further than the detour.** Replacing the pools changed 1,890 lines, saved 8 of them, and no head of a function. What
made the heads shorter was to put things that always go together into one struct, and that only became possible with lists
and slices as fields:

| Part | Lines of `src/` | Functions with 8 or more parameters |
| --- | --- | --- |
| Before the work | 16,916 | 41 |
| With inlining, section 38 and the texts of 13.3 | 16,842 | 41 |
| Pools are lists and slices | 16,834 | 41 |
| Tokens and comments are in the tree | 16,654 | 13 |
| The source is in the tree | 16,553 | 4 |
| One list for the text | 16,505 | 2 |
| At the end, with the repairs of bugs | 16,510 | 2 |

The tokens could have been in the tree before, as a pool. The program did not do it, because a second struct with pools cannot be a field of the
first one, and nobody had moved the pools themselves. So not every line of this gain is due to the new version: **about the 237 heads
without `tokens` nothing can be said for sure**. The source and the text need a slice and a list.

### The `let` for E5009

`10-counts/inline.sh` puts each `let` that is used once into the place of its use and asks the official compiler.

| | Before | After |
| --- | --- | --- |
| `let` tried | 280 | 279 |
| Accepted without the `let` | 215 | 218 |
| E5009, with a `mut` in the value | 50 | 52 |
| E5009, the value only reads | 9 | 9, the same ones |
| E5011 | 6 | 0 |

The nine are as in `expect(tree, mut facts, part, want_part(facts.fields[field].kind, s))`. When more tables go into one struct, more places overlap
the whole struct. That did not become a problem here, since `tree` is only read after the parser. But the one refusal of right
code in the new checks was this one again, and so was a test program: `append(mut rows, Name{start: 0, length: rows.len})`.
With lists as fields this form will be written often. It is the detour for which [step 10](10-judgement.md) proposes a change.

### What got worse

- **The source is copied.** C lends it as a slice, and 38.2 lets a field of a slice type begin only with `alloc_zeroed` or `alloc_filled`. So
  `tree.source` is a copy: one byte of memory for each byte of source, and a loop that C would not need. With a slice that a struct may borrow,
  this would be nothing; then the struct would need a lifetime, which 38.4 avoids on purpose.
- **C cannot read the text where it is.** A list cannot be a parameter of an exported function, only a world with one in it. C can change no list and get no
  address from a world, so a function copies the bytes out, 64 KiB at a time. The four C programs became 55 lines longer, `output.chi` and the four main modules
  33 lines longer. In return nobody has to give a buffer and a length.

### What stayed as it was, and why

- `types.with_brackets` with 8 parameters: it gets three tables of `Facts`, and `types.chi` cannot import the module of `Facts`, which imports it. A struct for these three
  would have to be a field of `Facts`, which is E4020. And `order.open`, whose 8 are not tables.
- The literal of `Tree`, `Names` and `Facts` at each opening: only an exported function returns a managed struct.
- The table of pairs: its heads and its rows are in one list, so a loop fills the heads. Two fields would be more direct, but they would be two more fields of `Facts`, or a struct in it.
- The links from row to row. A list of children in a node would be an element with a list.
- The list of modules is a slice from C.

## Speed and memory

Apple M5, macOS 27.2, processor time (user and system), medians of 61 runs, in turns forward and backward. All are built by the
same official compiler, v0.6.1, and write the same C but for what 11.8 chooses. Other work ran on the machine: the load was 5 to 8. Later rounds of single versions had
medians up to 12 % higher, and the last step was the slower one in each of them.

- `one`: a single file of 1.71 MB with 494,865 tokens. Its C has 7.5 MB.
- `many`: a library of 140 modules, 2.55 MB with 511,442 tokens, four copies of `src/` as it was before. Its C has 6.8 MB.

| Version | `one` | `many` | Peak memory `one` | `many` |
| --- | --- | --- | --- | --- |
| Before the work | 63.4 ms | 80.1 ms | 68.5 MB | 65.8 MB |
| The inlining and the settled texts (part 1) | 62.3 ms | 79.4 ms | 68.5 MB | 65.8 MB |
| Section 38 (part 2) | 62.7 ms | 79.9 ms | 68.5 MB | 65.8 MB |
| Pools are lists and slices | 59.0 ms | 75.8 ms | 51.2 MB | 48.4 MB |
| Tokens and comments in the tree | 57.7 ms | 75.0 ms | 51.2 MB | 48.4 MB |
| The source in the tree | 57.6 ms | 74.9 ms | 52.8 MB | 50.9 MB |
| One list for the text: **now** | 63.4 ms | 80.7 ms | 52.9 MB | 51.0 MB |
| Now, with `--check`, so without the text | 43.6 ms | 62.4 ms | 43.9 MB | 42.9 MB |
| Before, with `--check` | 47.9 ms | 69.1 ms | 58.4 MB | 56.9 MB |

"Now" is the state before the two last repairs, which changed the checks of structs and of the types of exported functions.
The middle half of the 61 runs was 3 to 7 ms wide, so a difference of 1 ms says nothing.

- **The memory fell by 22 to 23 %.** That is the slots: 12 bytes for each row of a pool, for generations that nobody asked for. The file `one` has 1.33 million
  rows in all tables, so 16 MB. The largest are the tokens, and the two tables with a row for each node.
- **Checking became 9 to 10 % faster.** Most of it came with the lists, which write no slots.
- **Writing the text became slower, and took all of that back**: about 6 ms for 7.5 MB. The first guess here was `append`, which takes one byte at a
  time. It was wrong for the most part. Variants of the compiler, 41 runs each in a round of its own, show where the time goes: 3 to 4 ms are the copy
  that hands the text to C. C gets it in parts of 64 KiB from a Chidoli function, since an exported function cannot take or give a list (35.2) and C cannot look into a world.
  Without this copy 2 to 3 ms stay in `one` and 1 to 2 in `many`, which is near the noise; they may be `append`. The other way to write numbers changes nothing. A `take` that
  gets the list as a slice is not faster.
  The list stayed, because 132 heads and 1,785 arguments are worth more here than 6 ms. **A way for C to read a list of a world would save the copy.**
- **The inlining of 11.8 brought nothing that can be seen here**: 1 ms, inside of the noise.
- **On Linux x86-64 the new version of the official compiler helped by itself**: the source as it was before this step, built by v0.6.1, is about 16 to 19 %
  faster than built by v0.6.0. This was measured later, and not by the author of this step. All numbers in the table above are from v0.6.1, so they do not show it.

## Counts

| File | Lines | Before |
| --- | --- | --- |
| `expressions.chi`, of it 97 by the settled rules of 13.3 | 1,770 | 1,892 |
| `emit.chi` | 1,387 | 1,482 |
| `check.chi` | 642 | 679 |
| `header.chi` | 342 | 369 |
| `values.chi` | 343 | 366 |
| `data.chi` | 471 | 493 |
| `storage.chi` | 211 | 233 |
| `declarations.chi` | 854 | 872 |
| `calls.chi` | 464 | 480 |
| `flow.chi` | 543 | 558 |
| `format_main.chi` | 66 | 56 |
| `output.chi` | 67 | 54 |
| `inlining.chi` | 269 | 254 |
| All other modules | 9,081 | 9,128 |
| All of `src/*.chi` | 16,510, 600 KB | 16,916, 646 KB |
| The four C programs | 565 | 510 |

Builds of `src/` by the official compiler were not counted one by one; they were about 30 to go on with the work, without those for wrong versions. 8 were refused:

| Codes | Number | Why |
| --- | --- | --- |
| E3001 | 4 | A name that a script had taken out of a head was still used. The notes made during the work have only 3 |
| E4007 | 1 | The same script gave an argument twice |
| E2002 | 1 | The same: `write_tree.source` |
| E3002 | 1 | A parameter with the name of an imported module |
| E5009 | 1 | A plain value beside a `mut`, see above |

Most of the change of `src/` was made by scripts: about 240 heads and their calls for the tokens, 120 for the source, 132 for the text. The compiler named each place that they had
missed. The first build after the change from pools to lists was accepted.

## Tests

In a fresh clone built from an empty `out/`. Everything ran on commit `2582902`. After the last repair, which changes only which error of a struct or union is
reported, `compile.sh` (without `--sanitize`), `compile_edge.sh`, `exports.sh`, `self.sh` and `changed.sh` ran again:

| Script | Result |
| --- | --- |
| `test/compile.sh`, also with `--sanitize` | 5,614 tests: 3,112 the same, 2,502 unsupported, 0 different. Before this step 2,960 were the same. None went back |
| `test/compile_edge.sh` | 9,825 programs, 0 differ |
| `test/changed.sh`, and with `-m` | 460 and 2,176 programs, 0 differ |
| `test/exports.sh` | 3,813 programs, 0 differ |
| `test/parse_forms.sh` | 58,032 files, 0 differ |
| `test/library.sh` | 12 libraries, 0 differ |
| `test/compile_stack.sh` | 3,591 files, 0 differ |
| `test/self.sh` | 6,000 files, stage 3 is stage 2, 0 differ |
| `lex`, `parse`, `parens`, `format` and their `_edge`, `usage`, `writes`, `attempts` | All pass |

All parts also ran on Linux x86-64 on commit `2582902`, with Clang, GCC 15.2 and sanitizers. That was not done by the author. 100 of 101 parts passed. `test/attempts.sh` did not: an awk function
in it had a parameter with the name of another function, which POSIX forbids and the awk of macOS accepts. It is repaired, and passes on macOS.

New in the repository: 120 small programs and 10 of several modules for section 38, two programs that run and a library with such worlds, and grids for the fields, for structs that contain themselves, for what is still reported after an
unknown type, and for each built-in function with an operand that is not known.

## Wrong versions of the compiler

58 versions, each with one change in the new or changed code, were built one at a time. Each was compared with the right compiler on about 4,300
programs of this repository, or run with the script that looks at its part.

| | Number |
| --- | --- |
| Limits and counts of the inlining | 16, all caught by `test/attempts.sh` |
| What a managed struct, its literal, its arenas and its elements are | 26: 25 caught, 1 changes no result |
| Sizes and the calls from C | 5, all caught, 3 of them only by `test/library.sh` |
| What has no type (13.3) | 11: 9 caught, 2 change no result |
| Of these, caught only after a new test | 4: one token more than 4,000; a large function after 4,000 tokens of small ones; the size of an element that is declared later; a world in parentheses |

The three that change no result, as far as a reading shows: an arena in a literal in another literal, where E4030 comes first; a literal expression whose part has failed, which cannot be,
because such a part is a literal too; and a field that was found, whose place has a type then and cannot have failed.

Whether the official tests alone would catch them was not measured.

## Errors for code that was right

- **E5009**, once in `src/`: `expect(tree, mut facts, part, want_part(facts.fields[i].kind, s))`. A `let` repaired it.
- E5009 in test programs, three times, each a plain value that is read beside a `mut` of the same place.
- E3002 for a parameter `memory` in a module that imports `memory`. The rule is right, and the name had to change.

## Bugs

| Bug | Found by |
| --- | --- |
| An array of a struct with an error, as a type of an exported function, was E4020. 17.2 was settled: a type with something unknown in its brackets is unknown as a whole | `test/exports.sh`, whose grids come from step 9. **No official test sees it**, and it was there until all of them were the same |
| The repair of that one was wrong in two ways, for about an hour: arrays of length 0 had a rule of their own in another module, which stayed; and `mut Arena` was no longer refused in `fn f(a: mut Arena) -> [2]Bad` | `test/exports.sh` again, in the run over everything at the end: 27 programs. The repair had been compared with 90 programs of the author's own, with neither a length 0 nor an arena in them, and not with the script that had found the bug. After the second repair 579 of 606 programs of this kind agree; the other 27 have `move`, which is unsupported |
| A struct that contains itself, and has another wrong field, such as a managed struct with `Option[S]` in it, got the error of the field. It is a cycle, E4011, first | **An independent random checker**, after a review without a finding and after all tests here had passed: about 17,500 programs on commit `2582902`. Structs that contain themselves were in the grids only without a field that is wrong beside it. 866 of 2,730 programs of a new grid were different. It is older than this step: `b: S` with `c: str` has it too |
| The error for a wrong name of a field came after that for a wrong type in a field before it. The official compiler reports the names of all fields first | The new grid for the bug above, when it also got wrong names |
| A shift by an amount without a type, and `insert`, `get`, `set`, `remove` and `handle_at` with an argument without one, kept their type | A new grid: each function and operator with one operand that is unknown, in doubt or wrong. No official test |
| `filled` and other parts of a length (5.3) were compared with the types of fields, so a second error was reported | A new grid of values in lengths |
| The script that made lists of the pools also changed `alloc_pool(` in the text of the runtime, which is C | Comparing the C for a large file before and after. Every official test with a pool would have shown it too |
| A builder of test programs in `test/stops.txt` passed two `mut` of one place | `test/compile_edge.sh`: a program that has to run did not |

Before this work 122 official tests were different, because their texts had changed; after the repair of the settled texts and the inlining
104, all of section 38. With section 38 it was 0.

Tests that did not test their subject, found by looking at the codes of each program:

- 42 of the 121 new small programs shared a helper that was itself refused (the `append` above). Both compilers agreed on all of them.
- Three grids had a parameter with an unknown type, a `mut` before something that is no place, or a `drop` of something that is no call. One such error hides all
  others.
- `test/programs/doubtful_cases.chi` has more than 20 errors with the settled rules. It is three files now.

## Hard to read

- **When an expression has a type after an error.** 13.3 and 17.2 are settled now and much shorter to follow than before, and 97 lines of special cases went
  away. But one sentence, "anything that needs an unknown one is itself unknown", leaves open what *needs* means. `1 == unknown` is a `bool` for the official
  compiler, and `1 << unknown` has no type; `i64(unknown)` is an `i64`, and `handle_at(p, unknown)` has no type.
- **Section 38 itself was easy.** It says for each rule which other one it changes. Nearly all of it was there already for pools: the commit changed 33 lines of `src/`.
  The layout, the C and the worlds needed no change at all.
- In `src/`: that `facts.nodes[i].bad`, `failed` and `literal` are three different things. The table in `docs/compiler.md` helped.
- The names of 11.8: a function *fits*, and its `need`, its `cost` and its *tokens* are each counted in another way. The examples with numbers decide it.

## Findings about the specification and the official compiler

- 13.3 does not say which operators and functions *need* the type of an operand, see above. The official compiler makes an exception for shifts and for the functions
  of a pool. A table would settle it.
- 17.2 says that in an exported function a type with an unknown type in its brackets is unknown as a whole. In `export "f" fn f(a: mut Arena) -> [2]Bad`, with an error in `Bad`,
  the official compiler still gives E4020 at `Arena`, as if it were known that the function opens no world. With the result `Bad` or `List[Bad]` it gives none. That is right for an array, which is never a world, but for a list as well, and the
  text says neither. This compiler follows the official one.
- `b.World{…}` in a wrong place is reported at `World` now, as 23.12 says. With v0.6.0 it was at `b`. `test/changed.sh` had left out two tests because of it, and has them now.
- No difference was found that is an error of the official compiler.
- For the language: **a struct with lists makes a world useful for text**, but C can only get it out through a copy. And a managed struct cannot be a field of another
  one, so a program has to choose which tables go together, once.

## Not tested

- The last repair of the compiler, and `test/attempts.sh` after its repair, with GCC and on Linux.
- `Saves` and attempts with such structs, generic structs, maps and columns are `unsupported`.
- The grids are complete for small forms. Two overlapping places are tried in pairs, not in threes.
- The gain of readability is counted only as parameters and lines. Nobody read the two versions side by side without knowing which one is new.
