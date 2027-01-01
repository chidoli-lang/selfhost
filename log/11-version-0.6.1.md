# Step 11: version 0.6.1, lists and slices as fields

2027-01-02, compiler v0.6.1 (`ef745685`, **implemented and reviewed, not accepted yet**), Claude Opus 5.6. Section 38 of the
specification: a list or a slice may be a field of a struct. It came into the language because of a
detour in this program. The compiler learned it, `src/` uses it, and this log counts what that changed. The author had written none
of the steps before and had not seen that work.

@@TIME@@

## The detours before and after

"Before" is `src/` at commit `ef570c0`, "after" is `src/` now. Both are counted with [`10-counts/counts.sh`](10-counts/counts.sh), which
got new lines for lists, `source` and `used`. The names are those of [step 10](10-judgement.md#the-detours).

| Detour | Before | After | What happened |
| --- | --- | --- | --- |
| Pools that nobody uses as pools: fields that are one | 23 | 0 | 20 lists and 5 slices now, with the list for the text and the source, which are new. No handle was ever kept, no row ever removed |
| `drop insert(…)` and every other `drop` | 66 | 33 | The 33 `insert` are `append` now, which gives nothing. The other 33 `drop` are of other calls |
| `+ 12` for a slot in the size of a table | 12 | 0 | The sizes of the rows are still written as numbers, and still unchecked |
| Functions with 8 parameters or more | 41 of 736 | 2 of 742 | See below |
| Parameters in all | 2,686 | 2,216 | 470 fewer, from 3.6 to 3.0 for each function |
| `tokens` beside `tree` in a head | 238 | 1 | The tokens are in the tree |
| `source` beside `tree` in a head | 178 | 58 | So is the source. The 58 have no tree |
| `out` and `used` in a head | 132 | 0 | One `out`, a list. 1,785 calls lost `mut used` |
| A `let` for a length before a loop, for E5011 | 6 | 0 | A list has no held rows (8.8), so `for i in 0..facts.fields.len` may give `facts` to a function |
| A `let` that only E5009 asks for | 59 | 61 | **Not better.** See below |
| Places that fill in a struct with tables | 16 | 11 | The struct of the tokens is gone. A function still cannot return such a struct |
| A loop that fills a table at its start | 4 | 1 | `alloc_filled` and `alloc_zeroed` do it, but for the table of pairs, see below |
| A row of a table as an `i32` parameter | 219 | 217 | Not touched: a list has no type for its index either |
| Fields that link rows by hand | 23 | 23 | Not touched: a list may be a field, but not of a row in another list |
| Lines with `nothing`, which is -1 | 382 | 378 | Not touched |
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

@@SPEED@@

## Counts

| File | Lines | Before |
| --- | --- | --- |
@@FILES@@

@@RUNS@@

@@TESTS@@

## Wrong versions of the compiler

@@WRONG@@

## Errors for code that was right

- **E5009**, once in `src/`: `expect(tree, mut facts, part, want_part(facts.fields[i].kind, s))`. A `let` repaired it.
- E5009 in test programs, three times, each a plain value that is read beside a `mut` of the same place.
- E3002 for a parameter `memory` in a module that imports `memory`. The rule is right, and the name had to change.

## Bugs

| Bug | Found by |
| --- | --- |
| An array of a struct with an error, as a type of an exported function, was E4020. 17.2 was settled: a type with something unknown in its brackets is unknown as a whole | `test/exports.sh`, whose grids come from step 9. **No official test sees it**, and it was there until all of them were the same |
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
- `b.World{…}` in a wrong place is reported at `World` now, as 23.12 says. With v0.6.0 it was at `b`. `test/changed.sh` had left out two tests because of it, and has them now.
- No difference was found that is an error of the official compiler.
- For the language: **a struct with lists makes a world useful for text**, but C can only get it out through a copy. And a managed struct cannot be a field of another
  one, so a program has to choose which tables go together, once.

## Not tested

- GCC, and every machine but this one.
- `Saves` and attempts with such structs, generic structs, maps and columns are `unsupported`.
- The grids are complete for small forms. Two overlapping places are tried in pairs, not in threes.
- The gain of readability is counted only as parameters and lines. Nobody read the two versions side by side without knowing which one is new.
