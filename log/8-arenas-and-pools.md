# Step 8: arenas, slices, lists, pools and handles

2027-01-01, compiler v0.5.0 (`19c06c25`), Claude Opus 5.6. Arenas, slices, lists, pools, handles, structs with a pool,
their functions, the rules that keep a view in its arena (9.6, 8.7, 8.8), their stops, limits, frame costs, errors and C.
The author had written none of the steps before and had not seen that work.

The work began at 00:18. The design was committed at 00:24, the first code of the compiler was written at 00:31, all errors were
found at 00:40, and the C was complete at 00:47. At 00:52 all official tests gave the same. From 01:09 to 01:14 the
repairs of step 7 were merged. The rest is tests and what they found. This log was finished at 04:21; only the closing tests came after it. There were no pauses.
Later the results of independent checks and of two reviews were repaired, see "Independent checks and review". Unless a line says something
else, the numbers in the other sections are from before that.

| Part | Time |
| --- | --- |
| Reading and design | 13 minutes |
| Writing until the first full run of the official tests | 16 minutes |
| Testing and repairs, with the merge | 3 hours 34 minutes |

## Counts

| File | Lines | In step 7 | What changed |
| --- | --- | --- | --- |
| `expressions.chi` | 1,855 | 1,620 | Types, modes, copies; the calls of 10 |
| `emit.chi` | 1,367 | 1,318 | Arenas and their ends, slices as arguments |
| `types.chi` | 728 | 621 | Rows of views, pools and handles, which kind each type is |
| `declarations.chi` | 712 | 587 | Where a type may stand, pool structs, types that are checked again |
| `check.chi` | 553 | 533 | Literals of pool structs, arenas |
| `flow.chi` | 536 | 511 | Small changes |
| `runtime.chi` | 508 | 331 | Arenas, pools, UTF-8 |
| `data.chi` | 493 | 473 | The order of the types in the C |
| `program.chi` | 456 | 419 | `b.rows`, the types in a type |
| `values.chi` | 354 | 278 | Slices, elements, positions of stops |
| `symbols.chi` | 308 | 278 | Small changes |
| `order.chi` | 292 | 270 | What a handle does not need |
| `storage.chi` | 231 | – | New: the C of the calls that work with arenas |
| `borrows.chi` | 221 | 122 | Rows held by a loop, arenas that are shared |
| `texts.chi` | 183 | 171 | Small changes |
| `compile_main.chi` | 175 | 174 | Small changes |
| `subset.chi` | 159 | 195 | Shorter: fewer features are left |
| `state.chi` | 152 | 150 | Small changes |
| `literals.chi` | 127 | 120 | Handles and pools in literals |
| `costs.chi` | 57 | 56 | Small changes |
| `places.chi` | 49 | 46 | Small changes |
| `library.chi` | 47 | – | New: the arguments of the built-in functions |
| All others, without a change in their length | 4,379 | 4,379 | |
| All of `src/` | 13,942 | 12,652 | |

New are `storage.chi`, the C of the calls that work with arenas, and `library.chi`, which says what each built-in
function takes. Before, this was written in four modules.

Runs of `chidoli check` on the source of the compiler: 24. Two were refused, both times with E5009 only: five reports in the
first check, and one after the merge. All six were a field of the struct that the same statement passes as `mut`.

The tests of `.tools/tests` with `test/compile.sh`:

| Result | Files | In step 7 |
| --- | --- | --- |
| The same | 2,525: 1,539 with errors, 400 that stop, 586 that run to the end | 2,113 |
| Unsupported | 2,628 | 3,040 |
| Different | 0 | 0 |

At the first full run one was different (`==` of two handles in a constant). A build before that had an error in the C of arrays with
handles, and 37 of the first 1,289 files were different.

More comparisons, all with the official compiler as the judge. The generators are not in this repository.

| What | Number | Differences at the last run |
| --- | --- | --- |
| `test/compile.sh --sanitize` | 5,153 files | 0 |
| `test/compile_edge.sh`: own programs, long and deep ones, stops, frames, and grids of small forms | 999 programs | 0 |
| `test/compile_stack.sh`: real frames against costs | 1,296 programs with 2,364 functions | 0 over the limit; the worst uses 0.37 of what is allowed |
| Test files with random changes | 48,000 before bugs 4 to 6, 12,000 after them | 0. In 26 of the last 12,000 another error of the same declaration is reported, which 13.3 allows |
| Random right programs with arenas, lists, pools, handles, many inserts and removals, and every way out | At the end 1,200 plain, 300 with sanitizers, and 400 with places that can stop. More were run before; they are not counted, because the script left out one seed in ten | 0 |
| Random right programs whose types name each other through handles, with lengths that are declared later | 1,300, and 1,800 more, of them 1,100 with sanitizers. Of the 1,800, 929 ran and the others were rejected by both | 0; 180 of the first 600 before the repair of bug 6 |
| Random wrong programs of ten functions | 8,000 before bugs 4 to 6, 4,000 after them | 0 |
| Random wrong declarations that contain each other | 27,000 without a wrong length in the brackets of a pool or handle, 12,000 with some | 0 without. 218 with some, all from the defect of the official compiler below. In about half of all programs another error of the same declaration is reported, which 13.3 allows |
| Each kind of value in each form in each use | 54,600 functions | 0 |
| Pairs of places in one statement (8.7) | 72,000 functions | 0 |
| Loops, holds and calls (8.8), and first values | 60,000 functions | 0 |
| Each type in each position (5.10) | 5,418 forms | 0; 994 before the repair of bug 1 |
| Literals of pool structs and calls of the `alloc_` functions with each kind of part | 2,700 functions | 0 |
| Exact frame costs | 75 shapes, each at the limit and one byte over it | 0 |

**The compiler as its own input.** `src/` needs modules, so this is step 9. But all modules can be put into one file, with the
names made different and a `main` that compiles a text in the file. This program of 469 KB is accepted. Built from the C of this compiler
it writes the same bytes as `out/compile`, for four test programs and for an input of 60 KB, and so does the official
build. With sanitizers there is no report.

**Can the test fail?** 92 wrong compilers were built on purpose, at least one for each rule of safety. The numbers are the programs that see it: of the 458 official tests that
use something of this step, and of about 850 programs of this repository (`test/programs`, the small ones, stops, frames and grids).

| Wrong on purpose | Official tests | This repository |
| --- | --- | --- |
| A field may be a view | 2 | 5 |
| A field may be a struct with a pool | 0 | 1 |
| A result, a payload or an element may be a view | 17 | 64 |
| A string is allowed as a result, a payload or an element | 6 | 11 |
| `mut` parameter of the type `str` | 1 | 12 |
| A local or a `ref` parameter may be an `Arena` | 2 | 20 |
| A view or a pool can be assigned | 5 | 12 |
| The bytes of a string can change | 2 | 3 |
| Elements of a `ref` parameter can change | 0 | 54 |
| Elements of a `let` slice can change | 3 | 1 |
| `copy` of a view or a pool | 3 | 18 |
| A view is used as a value without an error | 7 | 45 |
| The literal of a struct with a pool anywhere | 3 | 3 |
| A view or a pool without a first value | 5 | 20 |
| `zeroed()` of a view or a pool | 1 | 42 |
| `filled` with views | 0 | 19 |
| `rows` of a pool as a value | 4 | 19 |
| The result of a function is passed as a slice | 0 | 1 |
| Handles of all pools have one type | 5 | 39 |
| Any integer or other value as the row of `handle_at` | 0 | 8 |
| A pool needs no `mut` for `remove` | 26 | 80 |
| The arena is visible in its own capacity | 1 | 0 |
| 8.7: only the same place counts, not a part of it | 3 | 32 |
| 8.7: the whole of a place does not count | 0 | 36 |
| 8.7: every `alloc_pool` in the statement may share its arena | 0 | 0 |
| 8.7: two pools of one literal may not share an arena | 7 | 12 |
| 8.7: every call may share an arena, not only `alloc_pool` | 1 | 1 |
| 8.8: `insert` in a loop over the rows | 7 | 5 |
| 8.8: `remove` in a loop over the rows | 3 | 4 |
| 8.8: a function gets the pool in a loop over the rows | 8 | 3 |
| 8.8: a function gets the struct around the pool | 2 | 3 |
| 8.8: the rows stay held after the loop | 1 | 6 |
| 8.8: an inner loop ends the hold of the outer one | 1 | 3 |
| 8.8: only the first `rows.len` in the end of a range counts | 0 | 1 |
| 8.8: `append` is an error too | 1 | 2 |
| A negative capacity is no stop | 1 | 2 |
| The budget of all arenas is one byte smaller | 8 | 4 |
| The budget of all arenas is one byte larger | 2 | 1 |
| An arena gives its budget not back | 9 | 1 |
| An arena gives its memory not back | 2 | 1 |
| An arena begins without alignment | 0 | 2, with sanitizers |
| Elements without alignment | 19 | 2 |
| One element too much fits | 23 | 5 |
| The last element does not fit | 15 | 5 |
| Sizes can overflow | 5 | 3 |
| A negative number of elements is no stop | 6 | 3 |
| `alloc_zeroed` leaves what was there | 2 | 1 |
| A list takes one element too many | 4 | 4 |
| A pool has no memory for its slots | 24 | 6 |
| Slots are 8 bytes in the arena | 15 | 2 |
| Rows with the alignment of their type | 5 | 1 |
| All pools have one number | 3 | 1 |
| A new slot is taken before a free one | 0 | 1 (`slot_retired`) |
| A slot keeps its generation | 11 | 3 |
| A slot is used again after its last generation | 0 | 1 (`slot_retired`) |
| The first generation is what was in the memory | 0 | 1 |
| A handle with another generation is found | 10 | 3 |
| A handle of another pool is found | 2 | 1 |
| The moved element keeps its row | 3 | 2 |
| The moved row keeps its slot | 5 | 2 |
| `handle_at` of a row that is not there | 1 | 1 |
| `==` of handles without the generation | 4 | 1 |
| `==` of handles without the pool | 1 | 1 |
| UTF-8: surrogates are allowed | 2 | 1 |
| UTF-8: long forms are allowed | 2 | 1 |
| UTF-8: more than 0x10FFFF is allowed | 2 | 1 |
| UTF-8: C0 and C1 are allowed | 2 | 1 |
| UTF-8: a piece at the end is allowed | 2 | 1 |
| `copy_string` needs memory before it checks the bytes | 1 | 1 |
| `copy_string` gives the old bytes | 2 | 1 |
| `return` out of an arena leaves it open | 4 | 1 |
| `break` out of an arena leaves it open | 3 | 1 |
| `remove` moves no row | 8 | 2 |
| `clear` leaves the length | 23 | 4 |
| `set` writes nothing | 6 | 2 |
| A list is passed with its capacity | 32 | 8 |
| The rows are as many as the pool can have | 18 | 5 |
| An arena costs 32 bytes in the frame | 0 | 5 |
| A list costs 16 bytes | 0 | 5 |
| A pool costs 48 bytes | 9 | 109 |
| A handle has the alignment 8 | 5 | 5 |
| A handle costs 16 bytes | 5 | 9 |
| A handle is part of its own size | 2 | 126 |
| An error in the elements hides E4020 | 0 | 25 |
| An allocation with an unknown argument keeps its type | 0 | 1 |
| A negative number of elements stops only after the place in the arena | 6 | 3 |
| `set` and `get` find the last row for every handle of the pool | 10 | 2 |
| R0507 at the first pool | 51 | 21 |
| `remove` gives no slot back | 3 | 2 |
| The types are written in the order in which they were finished | 0 | 1 |
| A slice or a list contains its elements | 0 | 1 |
| The types in an array in brackets are not handled | 0 | 4 |

- **Not caught: one.** "Every `alloc_pool` in the statement may share its arena" changes nothing: a literal of a pool struct in another one, the only place where
  it could matter, is E4030 before.
- Two changes are only seen after 4,294,967,294 removals from one slot: a slot that is used again after its last generation, and a new slot taken before a free
  one. No official test does this. `slot_retired` in `test/compile_edge.sh` does, in 9 seconds.
- An arena that begins without alignment gives the right results on this machine. Even the official tests with sanitizers do not see it, because none has an arena inside
  one with an odd capacity and elements of more than one byte. The stops of this repository now run with sanitizers too.
- 16 of the changes had 0 in the repository at the first count, some in the official tests too. Programs were written after that for all but two: the one that changes nothing, and the arena in its own capacity, which one official test sees.

## Detours

| Place | Reason | Direct form |
| --- | --- | --- |
| The arena, the pools of paths and the counters are parameters of nearly every function of `borrows.chi`, `flow.chi` and `check.chi` | A struct with a pool cannot be in another struct, in a pool or in a result (5.10) | One context with all tables in it |
| `begin(mut paths, length)` after the literal of the struct | A function cannot give a struct with a pool as its result, so nothing can both make and fill one | A function `make_paths` |
| `let h = insert(mut rows, row)` with an `h` that nobody reads, 26 times in `src/` | A call with a result is no statement (E4017) | The call alone |
| Rows of the held pools are never removed, they only count down to 0 | A table made of `rows` and numbers has no way to take one out, and with handles each step would be a `match` | A removal at the end of the loop |
| `let last = l[l.len - 1]` before `append(mut l, last + 1)`; the same with every field that is read beside a `mut` | Exclusive access is decided for the whole statement | The value as an argument |
| Eight to eleven parameters in `storage.chi` | As above, and there is no value that holds references | A context with the references in it |

What `src/` itself uses of this step: 33 `alloc_pool`, 14 `alloc_filled`, 6 `alloc_zeroed`, 3 `alloc_list`, 29 `insert`, 4 `append`,
and an arena only in the four main functions. It has no `remove`, no `get` and no `set`: rows are found by their number, and nothing
is ever taken out of a table. So the compiler will not test the handles of the compiler in step 9.

## Errors for code that was right

- E5009 for a field read in the statement that passes the whole as `mut`: all six reports in the source, and most of the errors
  in the author's test programs. In the programs for the real frames it was all of the first errors.
- E4008 for a struct literal with its fields in another order than in the declaration, in three test programs.

## Bugs

Found by the official tests:

1. `==` of two handles in a constant was not known. The arrays with handles in them had a wrong C (37 of 1,289 files).

Found **after all official tests had passed**:

2. A `List`, a slice or a `Pool` with an unknown element in a wrong place gave no E4020, in 994 of 5,418 forms. Found by random changes of test files.
3. A literal of a struct with a pool lost its type if the element of the pool was doubtful, so an E6003 and an E4001 were missing. Found in
   the same way.
4. `alloc_pool(mut a, zork)` and the others have failed as a whole when the type of an argument is unknown, and `alloc_filled`
   also when its expected type is unknown. This compiler reported an extra E4001 or E5003. A generator should have found it, see below. It was
   found when its programs were packed into small files for the repository.
5. The elements of `[]T` and `List[T]` counted as parts of a struct, so there were circles (E4011) that are none. All such programs are
   wrong for another reason (E4020), but errors were extra or missing. Found by random declarations that contain each other: 647 of 9,000
   programs were different, together with bug 6 and the defect of the official compiler below.
6. **Right programs were rejected, or gave a C that no compiler takes.** Two defects, found by random declarations that contain each
   other, two hours after the official tests had passed:
   - `struct D { f: Handle[[n]Option[D]] }` was E4011. The walk that marks what stands in the brackets of a handle trusted the
     order of the rows. An array is made before its elements, but a type with brackets after them.
   - `struct Node { next: Option[Handle[Option[Node]]] }` was accepted, but the C used the type of the field before it was
     defined. Such a field is checked twice, because `Node` is not finished the first time, and the second check can make a new type. The C had the types
     in the order in which they were made. Now it has them by their depth.

   No official test has such a type, and neither had the author's random right programs: their types were fixed.

**Defects of the steps before**, repaired with this one:

- The memory for the rows of the types was counted with 32 bytes for each, and a row has 36.
- E4021 for a missing `mut` was reported before E4001 and E4009 of the call.

**In the tests**:

- The generator for bug 4 had a function `q` with a parameter `q`. That is E3002, and it hid all others. "2,700 the same" said nothing.
- 65 programs about stops had an E5009 in their common head. None of them ran. It was seen because no wrong compiler was caught by any of them. The script now
  asks that the official compiler accepts these programs.
- Three of the bodies had fields in the wrong order, and four new small programs had errors of the parser. Seen by asking for the codes.
- A grid had declarations with two wrong types. 13.3 allows both reports.
- The programs for the real frames had an E5009 each at first. The script counts that as a difference, so it was seen at once.

## Findings about the specification and the official compiler

- **An error is lost in the official compiler.** The error of `D` is not reported here, but it is if `D` stands first, if the length is right, or
  without the `Pool`:

  ```text
  struct A {
      f: Pool[[zork]D]
  }
  struct D {
      g: Bad
  }
  ```

  17.1(2) and 13.3 settle it: each declaration with an error gets one, and the two do not depend on each other. The same happens with `Handle`, and with a length of
  a wrong type (E4010). With a length that is a doubtful constant nothing is lost; the first version of this log said the opposite. This compiler reports both.

  It can also be an error too much. Here the official compiler reports an E4001 in `g`. By 17.2 there is none: `C` has a pool in its field, so it has an
  E4020 of its own and its name is doubtful. With `i64` in place of the inner `C` the official compiler says the same as this one.

  ```text
  struct B {
      f: Pool[[zork]C]
  }
  struct C {
      g: B
  }
  fn g(c: ref C) {
      let x: str = c
  }
  ```

  210 of the 218 different programs were kept, and 173 of them reduced. In 167 the official compiler loses an error, in 2 it has one too many, and in 4 both.
  When only the wrong lengths in the brackets of pools and handles are replaced by 2, all 210 give the same.
- 13.3 says that a type with an unknown type in its brackets is unknown as a whole. The official compiler still reports E4020 for
  `List[Bad]` where no list may stand. This compiler does the same.
- **A second lost error.** Here the official compiler reports only the E3001. The E4001 for `true` belongs to `main`, and by 17.1(2) it must be there:

  ```text
  let n: i64 = zork
  struct L {
      f: [n]i64
  }
  fn a(x: ref []L) {}
  fn main() {
      a([true])
  }
  ```

- **The order of errors.** 17.1 gives them in the order of the text. Here the official compiler reports 4:15 before 2:8:

  ```text
  union B {
      K1(A)
  }
  let k2: i64 = zork
  struct A {
      f0: Pool[[k2]B]
  }
  fn main() {}
  ```

- 5.4 lists what counts as containing: fields, payloads, elements of arrays, and the types in `Option` and `Result`. Slices and lists are not in the list, so they do not
  count. The author had read this as open.
- 13.3 does not say that an allocation with an argument of unknown type has no type. A call of a function of the program with such an argument has one.
- 6.10 does not say what a constant needs through a handle.
- The table of steps speaks of structs with a list and of payloads that are slices. 5.10 allows neither.
- The text decided every question about the order of free slots, about stale handles, about which stop comes first and about what an arena gives back.
- No official test has a type that contains itself through a handle and an `Option`, two functions that hold the same pool in one range, the result of a
  function as a slice, or an arena twice in one literal without `alloc_pool`. They are proposed: `s8_…` in `test/small_programs.txt`.

## Independent checks and review

Another checkout of step 8 was checked by others. `test/compile.sh`, also with sanitizers, `test/compile_edge.sh`, `test/compile_stack.sh`, `test/parse.sh` and `test/format.sh`
had 0 differences, and 1,018 programs did the same with GCC 15.2 on Linux. A review of the rules compared about 180,000 functions and 46,000 random
programs: no wrong program was accepted and no right one rejected. A review of the C ran 910 random programs against a model, 1.19
million lines of heavy use of pools, and 652 programs about order and the first stop. It found nothing wrong in pools, lists, slices and arenas. What
they did find follows. The repairs were made from 04:59 to 05:27, without a pause. The source of the compiler was checked 6 times after changes, and no check was refused.
Other work ran on the machine at the same time.

**A. A repeated field made a pool struct.** By 5.2 a field with an E3002 takes no part in other rules, so also not in 5.9. In both directions errors were
wrong: a struct with a second `a: Pool[P]` was refused as a field (E4020 too much), and what stood after it was not reported. No test repeated the name of a field with
another type, and neither did any generator of the author.

**B. The place of E4020 in a type with two errors.** The official compiler reports a slice or a list before what is in it, except as a whole
result or a whole parameter without a mode. A pool comes after what is in it. 13.3 allows both, but only equal places can be compared. The first version of the repair had
no exceptions. A grid of 2,706 types in 9 places showed them; now all 24,354 have the same place.

**C. The value of a constant with a wrong name.** `let Bad: i32 = 16777217` is an E3003. The compiler still used the value, so a length was
too large, the struct had no size, and errors of other declarations were missing. The author first took this for a defect of the official compiler; 13.3 says that such a
value is not known.

**D. Circles of constants.** With an E7003 there is no right order, and a literal was checked before the field that it gives a value to had a type.
An E4001 was missing. The fields get their types first now. This was also the open difference of steps 6 and 7.
Of 6,000 random circles 7 were different before, and of 12,000 none are now, apart from the defect of the official compiler with lengths in the brackets of pools and handles.

**E. A test that was missing.** A loop holds the rows, and a `defer` in it changes the pool (8.8). The compiler was right, and two official tests see it, but this repository had
nothing. The first program for it tested nothing either: it had a function `clear`, which is an E3002. It was seen because the wrong compiler was not caught.

**F. Two writes for a long string.** A `str` of 512 bytes or more was written in two parts, and 12.4 asks for one write. This was so since step 6. Now
it is one `writev` for all lengths. `test/writes.sh` counts the calls, and also lets them write 1, 7 or 600 bytes at a time, with an `EINTR` for every third.

**G. Warnings of GCC** for an allocation with a constant number that always stops, such as `alloc_zeroed(mut a, -1)`. The code after the stop
is never reached, so nothing was wrong. Now the number comes back from the allocation. The author had no GCC, so that the warnings are
gone is only known from reading the C, not tested.

**H. Time of clang** for many equal statements in one function, in seconds, one run each:

| Statements | Before | Now | Official C |
| --- | --- | --- | --- |
| 800 times `n += select(handle_at(p, 0) == h, 1, 2)` | 5.3 | 0.2 | 0.5 |
| 1,600 times | over 45 | 0.6 | 2.0 |
| 800 times `append(mut l, i)` | 1.0 | 0.7 | 0.3 |
| 1,600 times | 4.3 | 2.0 | 0.7 |

- The first came from `&&` in the comparison of handles, for which one pass of clang needs time with the square. `&` does the same here.
- The second came from a capacity that clang knows: all checks fold away, and one very large block is left. **It is still open in part:** time still grows with
  the square, now in the pass that removes conditions. An `append` that is a function of its own in the C needs 0.2 s for 1,600.

**Speed of loops**, processor time, median of 7 runs:

| Loop | Before | Now | Official |
| --- | --- | --- | --- |
| 4,000,000,000 times `append` to a list that is a `mut` parameter | 6.73 s | 6.71 s | 0.41 s |
| 2,000,000,000 times `handle_at` and `==` | 0.78 s | 0.70 s | 0.62 s |

The repairs cost nothing. But the first line is **open**: the function with the loop is `noinline`, so clang does not see that the elements do not overlap the list. With
`always_inline`, as 11.8 has it for small functions, the same C needs 0.40 s, and a loop on a local list is as fast as the official one. This belongs to the
functions of 11.8 that may be put into others, in step 9.

**I. Small things.** The function for pools has no parameter for the alignment any more, as it was not used. The handler of faults reads atomic objects, as 14.7 says. An empty
line in the C was missing.

**A break of the rules, without effect.** While it waited for a test, the author opened the output of another agent's task by mistake, and saw a few command
lines with pieces of test scripts that it was not allowed to read. It saw no source of a compiler, used nothing of it, and reported it itself.

**Can these tests fail?** Each repair was taken out alone, and the programs of both sides counted as above:

| Taken out | Official tests | This repository |
| --- | --- | --- |
| A repeated field does not count (A) | 0 | 2 |
| Slices and lists are judged first (B) | 0 | 28 |
| Not as a whole result or parameter (B) | 0 | 7 |
| A constant with a wrong name has no value (C) | 0 | 1 |
| Types of fields first in a circle (D) | 0 | 4 |
| What needs `copy` first in a circle (D) | 0 | 1 |
| 8.8 in a `defer` (E) | 2 | 1 |
| One write (F), with the compiler from before | – | `test/writes.sh` fails |

G, H and the atomic objects of I have no test: a program does the same with and without them.

After the repairs the author's generators ran again with new seeds: 4,000 random wrong programs, 12,000 test files with changes, 6,000 random declarations that contain each other,
6,000 more circles of constants, and 300 right programs. There were 0 differences, apart from other errors of the same declaration, which 13.3 allows. About half
of the changed test files use something that is still unsupported, so they say nothing. `test/compile_edge.sh` has 1,034 programs now, with 0
differences. The closing tests ran after this log was finished.

## Hard to read

- `Fact.bad` means three different things: an error in an expression, a type in the brackets of a handle, and a constant that cannot be
  computed. In `order.chi` it had to be found out which one is meant.
- That a node of an array comes before its elements, and one with brackets after them, is known only from the parser. A comment in
  `order.chi` said the opposite, and bug 6 is the result. `program.next_type` goes over the types in a type now, and says it once.
- A type can have two rows (`written_outside`), and one row can be found under two keys. The author needed the log of step 7 for it, not the code.
- `has_failed` and `is_known` are close, and the difference decides which second error is reported. Bug 4 was here.
- The order of the parameters of functions with ten of them.

What helped: one function that says which types a position takes, the tree of paths for 8.7, which took the pools of 8.8 without a change, and the
`switch` of `defer`, which became the end of an arena.

## Speed and memory

Apple M5, macOS, Apple clang 21, 21 runs of each in turn, processor time. The two inputs of 2,000,000 bytes were made for this and are not in the repository.

| Input | Command | Median | Smallest | Peak memory |
| --- | --- | --- | --- | --- |
| Structs, loops and numbers, nothing of this step | `out/compile` of step 7 | 87.6 ms | 87.0 ms | 86.6 MB |
| | `out/compile` now | 91.4 ms | 90.1 ms | 88.6 MB |
| | `chidoli check`, writes no C | 204.9 ms | 181.6 ms | 215.4 MB |
| Pools, lists, slices and arenas in each function | `out/compile` now | 83.9 ms | 82.2 ms | 84.9 MB |
| | `chidoli check` | 193.1 ms | 171.1 ms | 214.7 MB |
| All of `src/` in one file, 470 KB | `out/compile` now | 16.7 ms | | 18.8 MB |
| | `chidoli check` | 29.1 ms | | 37.6 MB |
| The C of that, 1.3 MB | `clang` with the flags of 14.9, 5 runs | 1,403 ms | | 150.5 MB |

So the step costs 4 % of time for programs that do not use it. When the compiler compiles itself, about 99 % of the time will be the C compiler.

The types are written by depth, with one walk over all types for each depth. In the worst case, 1,000 deep, this is 1,000 walks.

## Not tested or not done

- 14.15 asks that arms and ends that leave to the same point share a label. As in step 7, this is not done.
- The memory of the arenas could not be had (exit code 104). No test makes the system refuse it.
- The author did not use GCC or Linux in this step; the independent checks did. `test/compile_stack.sh` was not built for x86-64.
- The difference with a constant in a circle that step 6 left open ("Known differences" in the log of step 7) is repaired, see D below.
- A handle in C, and so the numbers in it, can only be seen with step 9.
