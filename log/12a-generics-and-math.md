# Step 12, first half: generic declarations, vectors and math

2027-01-02, compiler v0.6.1 (`ef745685`), Claude Opus 5.6. Sections 24 and 22 of the specification: generic functions, structs and
unions, and `Vec2`, `Vec3`, `Vec4` with the functions that need no lanes. Maps and columns are the second half. The author had written none of
the steps before and had not seen that work.

Start 11:50, first code 12:12, end 20:38 (JST), with a pause from 15:28 to 17:10 because the machine was restarted. The blocks are between notes and commits:

| Block | Time | Mostly |
| --- | --- | --- |
| Specification, `src/`, and the design in `docs/compiler.md` | 22 min | Reading and design |
| Generic declarations | 39 min | Writing |
| Vectors and the functions of section 22 | 27 min | Writing |
| Grids, limits, wrong versions, and their repairs; documents | 66 min | Testing with repairs |
| New limit programs, and the repair of what the independent check found | 60 min | Testing with repairs |
| After the pause: open questions, speed and memory, this log, and the run over everything | 65 min | Testing; most of it was waiting |
| Repairs after a review, and the run over everything again | 113 min | Testing with repairs; most of it was waiting |
| Repairs after the second review, and the run over what they touch | 30 min | Testing with repairs; half of it was waiting |

So about 22 minutes were reading and design, 66 writing, and 334 testing with repairs. **Testing and repairs took more time than all the
rest**, and the worst bug was found in the last third of it.

## What was written

| Part | Where |
| --- | --- |
| Uses, putting in of types, settling of type parameters, limits | `generics.chi`, 1,188 lines, new |
| What is kept of walks over long types | `answers.chi`, 69 lines, new |
| Copies of functions for each use, and the errors of phase 7 | `uses.chi`, 417 lines, new |
| Checks of calls, literals and cases with type parameters; vectors | `expressions.chi`, 650 lines more, 42 fewer |
| Types that wait for their declaration, and managed types of uses | `types.chi`, 413 more, 107 fewer |
| Operators and functions of vectors in C | `data.chi`, 209 more, 2 fewer |

The design "one check, then copies" held: the passes after the checks (flow, costs, inlining, C) needed few lines each, since they see only
functions without type parameters. What did not hold was the thought that a type can be finished when its fields are known. See the
worst bug.

## Counts

From [`10-counts/counts.sh`](10-counts/counts.sh), before (`c7884c8`) and after:

| | Before | After |
| --- | --- | --- |
| Lines of `src/*.chi` | 16,510 | 19,949 |
| Functions | 742 | 923 |
| Parameters in all, for each function | 2,217, 3.0 | 2,748, 3.0 |
| Functions with 8 parameters or more | 2 | 2 |
| `expressions.chi`, the largest file | 1,770 | 2,378 |
| Official tests that are the same | 3,112 | 3,539 |
| Official tests that are unsupported | 2,502 | 2,075 |

Of the 2,378 lines of `expressions.chi`, most are still one function for each kind of expression, but the file is long. Maps and columns should not go into it.

The official compiler was run on `src/` 68 times, without the builds of wrong versions. 16 were refused:

| Codes | Builds | Errors | Why |
| --- | --- | --- | --- |
| E5009 | 7 | 26 | A value that is read beside `mut facts`. 18 of them in one build |
| E4014 | 1 | 1 | A type that the author expected to be another one |
| E4001, E4014 | 2 | 6 | The same |
| E4001 | 1 | 1 | The same |
| E3001 | 1 | 2 | `min` and `max`, which are not there for integers |
| E3002, E4008, E4014, E4021 | 1 | 4 | A name that was there, and a field, a type and a `mut` that were forgotten |
| E4021 | 1 | 1 | A `mut` that was forgotten |
| E6002 | 1 | 1 | A `copy` that is not needed |
| E1009 | 1 | 1 | A name that is not written in the style of its kind |

## Detours

| Detour | Number | The direct form that the language does not allow |
| --- | --- | --- |
| A `let` that only E5009 asks for | 89, before 61. In 27 of them the value only reads (before 9) | `types.set_managed(mut facts.types, kind, is_managed(tree, facts, node, s))`. The value is found before the call begins, and nothing of it is kept |
| A row of a table as an `i32` parameter | 277, before 217 | A number that is an index of one list only. A distinct type would need a conversion at each index |
| Lines with `nothing`, which is -1 | 479, before 379 | An `Option[i32]` that is as short to use |
| Fields that link rows by hand | 26, before 23 | A list in an element of a list |
| `drop` of a value that nobody needs | 42, before 33 | None: this is what the language asks for, and it is short |
| A count beside a list that is used as a stack, in `Facts` | 3 | Taking the last element off a list |

The first two lines are from [`10-counts/inline.sh`](10-counts/inline.sh): 355 `let` that are used once were put into the place of their use, and 266 were accepted there. They were counted before the repairs after the review. **The `let` for
values that only read has tripled.** More tables went into `Facts`, as step 11 had expected, and most of the new ones are in `expressions.chi`.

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

- **E5009**, in 7 of the 16 refused builds. In each, a plain value of a field stood beside `mut facts`.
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
| **A distinct type as a field of a generic type that is used before its declaration: `copy` of it was accepted where it is not needed (E6002).** Whether the distinct type needs `copy` was recorded in one of two places. This accepted a wrong program | A second comparison of 12,400 random programs |
| `alloc_list(mut None, 1)`: E4001 in place of E4009. The first argument has no expected type (6.2). Older than this step | `test/changed.sh -m`. It takes its programs from `test/compile.txt`, so each step gives it new ones |
| Two C programs of the tests did not free their memory | `test/library.sh --sanitize` on Linux, where the sanitizers look for it |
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

### What a review found

Another agent read the code and wrote programs against its comments. All the tests above had passed.

| Finding | Repair |
| --- | --- |
| A right program became C that no C compiler takes, or an E4012 was lost, if the sizes of its types take more than 1,000,000 tokens. 24.6 has one limit for the uses and another one for types of declarations without uses, and both need sizes. **The comment said that E9001 follows, and that was not true** | 2,000,000, and the count no longer begins again in between |
| A stop (R0504) in the compiler for a union with 58,032 cases and some tens of types of it. The room for fields was half of the tokens, but a case without a payload is one token and one field | A room of its own for the fields. That alone does not help for constants, where no limit counts before phase 7: a case in one now finds the type of its own payload only |
| 4,000 calls with a long type of a parameter took seconds. A walk went through a type again at each place where it stands, and through the whole type again for each call | A part that was laid over the same type is passed over. What came of a long type is kept (`answers.chi`) |
| Three sentences in the documents and comments were wrong or hard to connect, and four fields had a second meaning that was not written where they are declared | Written there |

The third one had two causes, and the repair of the first one alone made the programs of the review fast. A program with 24,000 *different* parts in the type of a parameter, and 10,000 calls
in 280 kB, still took more than 20 s. With the table it takes 0.03 s. To test the table, a compiler that keeps the answers for all types, short ones too, was compared on 6,109 programs: all the same.

The repair had a bug of its own. The tables became larger than the 1 GiB that C can give a library (35.6), so files of more than 1 MB with a generic declaration could not be compiled. The comparison with the version before
found it, and the longest text that is allowed is a test now. Tables for the worst case of everything at once do not fit into 1 GiB, so the compiler has one place where a table can be full, and says E9001 there. Only a program that exceeds the
limits can come to it. That place was tried with a compiler that has less room, on 6,119 programs: it never stopped, and said E9001 for 681 of them.

`limits_generics.sh` has 19 programs for this. The version before fails for eleven of them: wrong C, a lost error, a stop, or more than a minute. 7 small programs have
long types in different states, and one has a part of a type over two types.

A C compiler took minutes for the C of four limit programs, two of them new, and that held back all programs after them. One is smaller now. Of the other three only the
check is compared, so **nobody builds the C of a program whose uses come to almost 1,000,000 tokens in one function**. And `test/compile_edge.sh` could not end on Linux within 25 minutes: a `gsub` for
each line of the long programs takes mawk minutes, and each share makes all programs. They are put together without it now, byte for byte the same.

### What a second review found

The same agent looked at the repairs. No kept answer was wrong, in 2,187 programs. It found a second table that was too small, older than the repairs:

| Finding | Repair |
| --- | --- |
| **A right program of 332 bytes stopped the compiler (R0504)**: a struct with 12 type parameters, and one with five fields that give `T` for each of them. The search of 24.2 had room for two edges for each node, but a type argument can have three. Neither the tests nor the two comparisons of random programs had five such fields | Room for three |
| The same stop for the table of types, with 46,500 constants that each look into a type with 64 type arguments. The author found it while the bound of each other table was written down, as the review asked. No limit counts constants before phase 7 | The types that are made from others are counted apart, and there is an E9001 when they are too many |
| Seven programs of the random comparisons with a different second error, and small ones for their causes | See below |

Now the most that one token or node can add to a table stands beside its size, and `dense` in `limits_generics.sh` makes 14 programs, almost only of that form. The version before stops for eight of them.
**A bound that is only thought is not one: the comment said "two edges" and nobody had counted them.**

A gap stays. After such a program has filled the table, its bodies find no new types, so errors in them are lost: with 46,500 such constants and six wrong bodies the official compiler reports six errors, and this one four. The
program is refused in both.

Three causes of different second errors now follow the official compiler, since each was a small change: a use of a generic type in a circle, a call with an unknown type argument, and a value with an unknown length for a part whose
type has type parameters. 87 of the 88 programs that the random comparisons had kept are the same now. The last one is the array type in the findings.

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
- 1,000 functions for types in which a length is not known, 120 programs with a generic type in a circle with a constant, 88 with a `copy` of a distinct
  type inside of generic types, and 95 small programs for the other kinds.

The second comparison found four more programs, all with many errors. One was a bug, and its cause was again the order: the new tests turned the declarations, but no grid had a distinct type in a
generic one with a `copy` too much. Three are the open questions below.

A comparison was made on `566609c` with new seeds: 1,500 programs of modules and 1,500 libraries without a difference, and 2 of 2,000 single files. Both differed only in the number of errors after
the 20th, by one. Each was made shorter by a script, and each is explained by one place where the specification can be read in two ways (below).

After the last repairs it was made again on `6ea8b95` with new seeds: again 1,500 numbers of modules and 1,500 of libraries without a difference, and 2 of 2,000 single files. Those two are in the findings.

## Wrong versions of the compiler

97 versions, each with one change in the new code, were built one at a time and compared with the right compiler on programs that this repository has or makes. 5 of them could not be made any more at the end,
because their line is gone, and one is what the code does now. 25 that had been found late, or not at all, were made again from the code at the end and compared on 6,052 programs (small programs, grids and limits of
generic declarations, `test/programs`, and all of them turned). The others were compared with the code of their time.

| | Number |
| --- | --- |
| Caught | 84, and 18 of the 25 that were made again are among them |
| Not caught: no error and no result changes | 7 |

After the review 14 more were made for its repairs, and compared on the small programs of this step, the grids of generic declarations and the limits. 12 are caught, 5 of these only after a new test: a part of a type over two
types, an answer for another list of type arguments or another written type, and constants that look into all cases. Two change nothing: numbers of pairs that are all one
higher, and whether the types were `unsure` is no part of what is kept, since the two types decide it.

After the second review 11 more: 8 are caught. Three change nothing in any program that was tried: no check of the room for fields, no room of its own for the last 65 types, and no new start of `refused` in each round
of the checks. The first two are only there in case the reckoning is wrong again.

Of the others, several were caught only after a new test; how many was not counted. The seven of the table, as far as reading the code shows:

- `strings_shared`: each copy of a function writes its own C text of a string. The C is longer, and the programs do the same.
- `digits`: the order in which copies with numbers in their names are written. 24.9 leaves it open. The C differs.
- `cycle_measure`: a growing type is not taken out before it is measured. The limit on tokens ends it too, and the program has E4033 already.
- `lay_same_declaration`: whether a type argument is of the same generic type is not asked when it is laid over. The argument is compared with the whole type after that, with the same error.
- `match_seen`: what a `match` has seen is noted with the cases of the use and not with those of the declaration. Both are cleared and read at the same place.
- `unused_other`: a type parameter with the name of another one, or with a wrong name, is reported as not used too (E4031). Its error in the name hides that.
- `x_settled_before`: a type parameter that was settled is lost after an argument with an unknown length. The specification is open there; see the findings.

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
- **A generic type in a circle (E4011): is a use of it a type with an unknown size, or an unknown type?** 13.3 gives a struct with E4011 an unknown *size*, and a type with such a
  one in its brackets an unknown *size* too. So the type itself is known, and a constant of this type with a wrong value has E4001, which makes its name doubtful (17.2). That is how the
  official compiler treats a struct without type parameters. With type parameters it acts as if the whole type was unknown:

  ```
  struct Box[T] {
      added: [2]Box[T]
  }
  let c: Handle[Box[i32]] = true
  fn l() {
      c = zeroed()
  }
  fn main() {}
  ```

  Here it reports E4011 and E5003 at `c = `, but only E4011 if `Box` has no `[T]`. The same is seen with a field `[]Table[u8]` where `Table` is in a circle (E4020 in the structs and functions around it). This compiler
  does the same now. By 13.3 alone a use should not differ from a struct without type parameters, so the specification should say it.
- **The type of a call when a type parameter is unknown but the result does not name it.** 24.4, point 5: "The result has the result type with the settled types in it".

  ```
  union G {
  }
  fn any[T](k: ref T) -> f64 {
      return 1.0
  }
  fn p(x: ref G) {
      let y: bool = any(x)
  }
  fn main() {}
  ```

  `G` has E4013, so the type of `x` is unknown and so is `T`. By point 5 the call is an `f64`, and `y` has E4001 too. The official compiler gives no second error, but gives it when `any` has no
  type parameter. For it speaks only "anything that needs an unknown one is itself unknown" (13.3), if a call needs its type arguments. This compiler followed point 5 first, and does as the official one now.
- **The same for an argument with an unknown length in its type**, which is not an unknown type (13.3, 17.2):

  ```
  fn last[S, T](a: ref T, b: ref S) -> T {
      return copy(a)
  }
  fn take(v: bool) {
  }
  fn f1(a: ref u8, b: ref [n]u8) {
      take(last(a, b))
  }
  let n = n
  fn main() {}
  ```

  `T` is settled by `a`, so by point 5 there is an E4001 at `last` beside the E7003. The official compiler reports only E7003, and this one now too. 24.4 does not say what such an argument settles.
- **A value with an unknown length, used for a part that has type parameters.** With `let n: i64 = zork` and `struct G[T] { a: [n]T }`, does `G{a: a}` need a `copy` of `a: ref [n]u8` (E6001)? The official compiler says nothing there, nor
  with `a: T`, but gives E6001 for `let r = a`. 13.3 does not say it clearly. This compiler does the same now.
- **An array type with an unknown element type, as the result of a generic function or the field of a generic struct.**

  ```
  struct Plain {
  }
  fn arr[T](v: ref T) -> [3]Plain {
      for {}
  }
  fn g() {
      let y: bool = arr(1)
  }
  fn main() {}
  ```

  `Plain` has E4013, so what its name gives is unknown (17.2). The official compiler reports E4001 at `arr` too. It does not if `arr` has no type parameter, and not for a parameter `v: ref [3]Plain`. With
  `-> Plain` or `-> Option[[3]Plain]` it reports nothing else in either case. By 13.3 "anything that needs an unknown one is itself unknown", so this compiler gives only E4013. 13.3 names types "written with
  brackets that has an unknown type in it", but does not say whether `[3]Plain` is one. Found by the last random comparison, in the count after the 20th error. Not changed.
- **A generic union with a payload that is too large (E4012): has a use of it an unknown size, or an unknown type?** The same question as for a circle:

  ```
  union Event[A] {
      Int([16777217]u8)
      B(A)
  }
  struct Names {
      part_0: List[u64]
      added: Event[u8]
  }
  fn p(w: mut Names) {
      for i in 0..w.part_0.len {
          w.part_0 = zeroed()
      }
  }
  fn main() {}
  ```

  The official compiler reports only E4012, and E5003 at `w.part_0 = ` too if `Event` has no type parameter. This compiler reports both in either case. Found by the last random comparison, after the last repairs, and not changed.
- **One more program of that comparison is not explained yet:** in a wrong program of 766 lines with 50 mistakes this compiler gives an E4026 for a `match` that the official one does not give. No short program with
  this difference was found. These two and the program with `[3]Plain` are the differences that are left: more errors or fewer in a program that both refuse.
- **A circle of 5.4 with `List[Q[A]]`**, where `Q` is managed: no E4020 from the official compiler, but one for the same circle without type parameters.
- 13.3 allows more than one order of errors in one declaration, and the official order had to be found by trying: a size (E4012) comes before a missing `copy` (E6001), a
  cycle of a constant (E7003) before all others, a wrong number of types in brackets (E4032) before the circle it would make. A
  sentence "the order of the official compiler is" would save each new implementation this work.
- No error of the official compiler was found that accepts a wrong program or refuses a right one.

## Speed and memory

Apple M5, macOS 27.2.1, processor time (user and system), medians of 31 runs, in turns forward and backward. Both are built by the official v0.6.1. The machine was busy: the
load was 21 to 25. The middle half of the runs was 7 to 13 ms wide, which is more than most of the differences.

- `one`: a single file of 1.74 MB. Its C has 7.5 MB. `many`: 140 modules, with 6.5 MB of C. Neither has a generic declaration.
- `uses`: 1.18 MB of generic functions and their uses, with 11.0 MB of C. The version before cannot compile it.

| Version | `one` | `many` | `uses` | Peak memory `one` | `many` | `uses` |
| --- | --- | --- | --- | --- | --- | --- |
| Before (`c7884c8`) | 76.5 ms | 91.1 ms | | 53.7 MB | 47.6 MB | |
| Now | 83.5 ms | 94.7 ms | 129.1 ms | 53.4 MB | 46.9 MB | 90.8 MB |
| Before, `--check` | 48.5 ms | 63.5 ms | | 44.5 MB | 39.6 MB | |
| Now, `--check` | 50.8 ms | 67.3 ms | 82.1 ms | 45.2 MB | 39.9 MB | 79.1 MB |

On Linux (x86-64, clang 21, the machine had nothing else to do, load below 1), the same files and 31 runs:

| Version | `one` | `many` | `uses` | Peak memory `one` | `many` | `uses` |
| --- | --- | --- | --- | --- | --- | --- |
| Before | 87.9 ms | 87.1 ms | | 52.8 MB | 46.5 MB | |
| Now | 92.6 ms | 91.0 ms | 145.7 ms | 52.5 MB | 45.9 MB | 89.0 MB |
| Before, `--check` | 58.4 ms | 61.5 ms | | 44.1 MB | 38.9 MB | |
| Now, `--check` | 61.8 ms | 65.2 ms | 95.0 ms | 44.6 MB | 39.2 MB | 77.8 MB |

**A program without generic declarations takes 4 to 6 % longer than before**, and the same memory. The cause was not looked for. 3 to 4 ms are in the checks, in both programs. These numbers
are the better ones, since the other machine was busy.

## Tests

In a fresh clone built from an empty `out/`, on commit `6ea8b95`:

| Script | Result |
| --- | --- |
| `test/compile.sh`, also with `--sanitize` | 5,614 tests: 3,539 the same, 2,075 unsupported, 0 different. Before this step 3,112 were the same. None went back |
| `test/compile_edge.sh` | 17,924 programs, 0 differ |
| `test/compile_stack.sh` | 4,041 files, 1,518 of them programs, 0 differ |
| `test/exports.sh` | 3,833 programs, 0 differ |
| `test/self.sh` | 6,006 files, stage 3 and stage 2 the same, 0 differ |
| `test/changed.sh`, `test/changed.sh -m` | 568 and 2,314 programs, 0 differ |
| `test/library.sh`, also with `--sanitize` | 13 libraries, 0 differ |
| `test/usage.sh`, `test/writes.sh` | 0 differ |
| `test/lex.sh`, `lex_edge.sh`, `parse.sh`, `parse_edge.sh`, `parse_forms.sh`, `format.sh`, `format_edge.sh`, `parens.sh`, `parens_edge.sh`, `attempts.sh` | 0 differ |

All of them ran on Linux, `compile.sh`, `compile_stack.sh` and `library.sh` with GCC 15 too. On macOS `compile.sh`, `self.sh`, `changed.sh`, `exports.sh`, `usage.sh` and `writes.sh` ran on this commit, and `compile.sh --sanitize`; the
others ran there on `566609c` and the last row on `c960401`, before the repairs of the reviews.

New in the repository: 189 small programs, `generics.chi` and `vectors.chi` in `test/programs`, five scripts (`grids_generics.sh`, `grids_vectors.sh`, `grids_orders.sh`, `limits_generics.sh`, and the awk program
`reverse.awk`).

## Not tested

- Which errors are lost in all when the table of types is full.
- The speed after the repairs of the second review. They add one comparison for each type that is made from others.
- Programs with more than three declarations that are generic in each other, in all orders. Only four orders are in the repository.
- The bits of the results of vectors on a processor without the same rounding.
- Wrong versions that no test catches are named above.
