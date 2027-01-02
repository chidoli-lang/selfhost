# Step 12, first half: generic declarations, vectors and math

2027-01-02, compiler v0.6.1 (`ef745685`), Claude Opus 5.6. Sections 24 and 22 of the specification: generic functions, structs and
unions, and `Vec2`, `Vec3`, `Vec4` with the functions that need no lanes. Maps and columns are the second half. The author had written none of
the steps before and had not seen that work.

Start 11:50, first code 12:12, end @END@ (JST), no pauses. The blocks are between notes and commits:

| Block | Time | Mostly |
| --- | --- | --- |
| Specification, `src/`, and the design in `docs/compiler.md` | 22 min | Reading and design |
| Generic declarations | 39 min | Writing |
| Vectors and the functions of section 22 | 27 min | Writing |
| Grids, limits, wrong versions, and their repairs; documents | 66 min | Testing with repairs |
| New limit programs, and the repair of what the independent check found | @R@ min | Testing with repairs |
| Speed and memory, this log, and the run over everything | @L@ min | Testing; most of it was waiting |

So about 22 minutes were reading and design, 66 writing, and @T@ testing with repairs. **Testing and repairs took more time than all the
rest**, and the worst bug was found in the last third of it.

**Work in progress:** words between two `@` are numbers that are not measured yet, and the work was paused for a restart of the machine at about 15:30.

## What was written

| Part | Where |
| --- | --- |
| Uses, putting in of types, settling of type parameters, limits | `generics.chi`, 1,029 lines, new |
| Copies of functions for each use, and the errors of phase 7 | `uses.chi`, 401 lines, new |
| Checks of calls, literals and cases with type parameters; vectors | `expressions.chi`, 669 lines changed |
| Types that wait for their declaration, and managed types of uses | `types.chi`, 515 lines changed |
| Operators and functions of vectors in C | `data.chi`, 211 lines changed |

The design "one check, then copies" held: the passes after the checks (flow, costs, inlining, C) needed few lines each, since they see only
functions without type parameters. What did not hold was the thought that a type can be finished when its fields are known. See the
worst bug.

## Counts

@COUNTS@

@BUILDS@

## Detours

| Detour | Number | The direct form that the language does not allow |
| --- | --- | --- |
@DETOURS@

The last function of this kind is `expressions.settle_part`: three values are taken out of `facts` before it is given with `mut`.

### Generic functions in `src/`

**One.** `push[T]` in `generics.chi` writes at the end of the used part of a list, for lists of three element types; without it there would be
three copies. It removed one detour and no more, and none was forced.

Functions that are nearly the same stayed, for example `part_to_put_in` and `part_to_judge`, and `signed_result` and `unsigned_result`. They differ
in what they compute, and a generic function can compute nothing with a value of its type parameter: it can copy, pass and store
it. The tables of this compiler have rows of different structs with fields of the same meaning, such as `next`. A generic function cannot ask for a
field `next`. **So generic functions serve containers, and this program has only lists, which the language has already.**

### What would have made this step easier

1. **A way to say that one pass has seen a row.** The worst bug was a size that was used before it was known. It is -1 then, a right `i32`. An
   `Option[i32]` for it would have been a stop or an error; it was not chosen since each of about 40 uses would need an `if … is`. A shorter way to
   take the value of an `Option` that has to be there would decide it.
2. Parts of a slice, and taking the last element off a list. Each stack here is a list and a count beside it, or a list that only grows.
3. A `match` with an arm for all other cases. `select` and chains of `if` stand in for it.
4. A `_` for a name that nobody reads, in loops and patterns.
5. Arguments that only read beside a `mut` of the same place, where the read is finished before the call (E5009, as in steps 10 and 11).

## Errors for code that was right

- **E5009**, in @E5009@ of the refused builds. In each, a plain value of a field stood beside `mut facts`.
- E3002 for a local that has the name of a function: in `src/` once, and in about ten test programs, where it hid what they were for.
- E3001 for `min` and `max`, which the author expected to be there. Section 22 has none for integers.

## Bugs

| Bug | Found by |
| --- | --- |
| **A generic type that stands before its declaration in the file, in a field: its size was taken before the declaration was finished.** Right programs became C that no C compiler takes ("unknown type name"), one stopped the compiler itself (R0104 in `output.chi`), a second error was missing or too much in others, and a program with a type that is too large was accepted | **An independent comparison of 12,700 random programs** with the official compiler, and at the same time the author, while writing a test for a wrong version that nothing had caught |
| `E4020` for an argument in parentheses stood one column too early | The same comparison |
| A struct that contains itself and names a generic type with the wrong number of types: E4011 in place of E4032 | The same |
| `[big, big]`, too large and without the `copy` it needs: E6001 in place of E4012. Older than this step | The same |
| A constant in a cycle with another error: E7003 was not the one that is reported. Older than this step | The same |
| A type with a length in it that is not known was taken as surely different in a type argument, so E4001 was too much | The same |
| A world of an exported function, with a field of an unknown size: its fields were not checked. Older than this step | The same |
| `E3013` in place of `E3007` at an exported function with a wrong name and no start line. Either is allowed by 13.3 | All official tests with their declarations in the opposite order |
| After the limit of 24.6, a payload that was looked into before kept its type; and the name of a field that does not exist counted for the limit | New limit programs, for wrong versions that nothing had caught |
| A struct of a use that is too large was E4012 only if something used it | The official tests with each function made generic |
| A stop (R0201) in the compiler: `select` evaluates both values, and one was an index of a row that is not there | The same |
| The C did not build for the payload of a type that only a head names | A grid of running programs |
| The place of E9001 for types in declarations without uses | Programs at the limits |
| The C of a string was written for each copy, and the long names of copies had no room | A program made to be as bad as possible |
| No file could be opened whose name has more than 255 bytes, though the limit was meant to be 4,096 | A test folder with a long name |
| E4007 after an expected type in a case; `distinct Vec2` was accepted | Grids of generic declarations and of types |
| 15 official tests of vectors were different at first | `test/compile.sh` |

### Why the tests of this step had missed the worst one

All official tests agreed, and 14,571 programs of `test/compile_edge.sh`. **The author writes a declaration before its uses, and so do the official
tests.** Nobody had decided that, so nobody saw it. Inside a circle a type stands before its declaration too, and the grids had circles, but
only with errors in them, so their C was never made.

The others are two things in one program that were tested one at a time: parentheses and a list as an argument, a circle and a wrong number, a
size and a copy.

What was added against it:

- `test/reverse.awk` turns a program around, declaration by declaration. `test/grids_orders.sh` makes the turned version of all programs in `test/programs`, all small ones and all
  grids of generic declarations, and 224 programs that run, with four orders of a type in a type in a type.
- All 5,604 official tests without modules were turned around once: 0 different after the repair of E3007, where both compilers take the program.
- 1,000 functions for types in which a length is not known, and 80 small programs for the other kinds.

## Wrong versions of the compiler

@MUT@

## Tests that did not test their subject

- `s12_main_generic` had only E3006, which hides all others. `test/compile_edge.sh` refuses such programs, and named it.
- Some grids had a local with the name of a function (E3002), or an arm `_` in a `match` (an error of the grammar). Reading the codes of each group
  of programs showed it.
- A run over wrong versions used a list of files that another script had overwritten. It was thrown away and repeated.

## Hard to read

- **Specification, 24.6.** What counts for the limits needs three readings: the tokens of a use, the types of declarations without uses, and what a body
  looks into are counted apart, and each has its own place for E9001. The example with `S0` helped more than the rules.
- **24.4, point 4**, says in one sentence what is laid over what, what is found in several places, and what a function does that calls itself. It is right and complete,
  but it was written down as code to be understood.
- **13.3 and 17.2 for types in brackets.** Whether a type is unknown, or known with an unknown size, or known with an unknown length, are three things, and most bugs of the
  second error were in between.
- In `src/`: that a type can be a row whose facts are not there yet. Nothing in the type of the row says it. Now `waits` does, and
  `docs/compiler.md` says who has to ask for it.
- `facts.nodes[i].bad` and `failed`, as the author of step 11 wrote.
- The passes in `src/` are easy to find from `check.chi`, and the table of data in `docs/compiler.md` was enough to begin after 20 minutes.

## Findings about the specification and the official compiler

- **`Option` in a field with a type parameter.** `struct S[T] { o: Option[Part[T]] }`, where `Part` has a field that is E4020. Does `x.o` as a value need `copy` (E6001)? The
  official compiler gives no error there, but gives one for a parameter with the same type `Option[Part[T]]`. This compiler gives it in both places. 24 does not
  decide whether one field that surely needs `copy` is enough when another one is wrong.
- **A generic type in a circle (E4011)** as a part of the type of a constant that stands as a length: `let n: Handle[X[bool]] = zeroed()` with `d: [n]u8`. Without type parameters the official
  compiler counts E4010 for the struct with `d`, so its name is in doubt (17.2). With them it does not. This compiler treats both alike. It changes which second error is
  reported, in programs with three errors.
- **A circle of 5.4 with `List[Q[A]]`**, where `Q` is managed: no E4020 from the official compiler, but one for the same circle without type parameters.
- 13.3 allows more than one order of errors in one declaration, and the official order had to be found by trying: a size (E4012) comes before a missing `copy` (E6001), a
  cycle of a constant (E7003) before all others, a wrong number of types in brackets (E4032) before the circle it would make. A
  sentence "the order of the official compiler is" would save each new implementation this work.
- No error of the official compiler was found that accepts a wrong program or refuses a right one.

## Speed and memory

@SPEED@

## Tests

@TESTS@

## Not tested

- GCC, and Linux: nothing was run there. The scripts were written for a POSIX `sh` and awk, but only run with those of macOS.
- Programs with more than three declarations that are generic in each other, in all orders. Only four orders are in the repository.
- The bits of the results of vectors on a processor without the same rounding.
- Wrong versions that no test catches are named above.
