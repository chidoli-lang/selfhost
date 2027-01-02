# Step 12, speed: `--check` in less time and memory

2027-01-02, compiler v0.6.1 (`ef745685`), Claude Opus 5.6. Nothing was taken in. The program and its data were put into a form that
costs less, without a change of any output and without giving up a check of the language. The start is the first half of
[step 12](12a-generics-and-math.md). Work on step 12 went on beside it, and was merged at the end.

The rules: each change alone, measured against the version before it, and kept only if it gives about 1 ms of 72, clearly less memory, or a
simpler source at no cost. Nothing that is harder to read for less than that.

## Result

| | Time before | Time after | | Peak before | Peak after |
| --- | --- | --- | --- | --- | --- |
| `many`, `--check` | 73.6 ms | 55.0 ms | −25 % | 47.1 MB | 39.8 MB |
| `one`, `--check` | 65.8 ms | 50.8 ms | −23 % | 48.1 MB | 41.0 MB |
| `many`, to C | 103.7 ms | 85.1 ms | −18 % | 56.1 MB | 48.8 MB |
| `one`, to C | 95.6 ms | 81.3 ms | −15 % | 56.6 MB | 49.6 MB |
| `src`, `--check` | 25.2 ms | 19.7 ms | −22 % | 18.4 MB | 15.4 MB |

Linux, x86-64, clang 21, `-O2`, processor time (user and system), medians of 21 runs in random order, alone on the machine and only on its
fast cores. Both are built by the same official compiler. "Before" is step 12 with its later repairs, "after" is the same with this step merged.

- `one`: a single file of 2.1 MB with 561,000 tokens and 270,000 nodes. `many`: the same kind of source in 201 modules. Both are made from the modules of `src/`.
- `src`: the compiler itself, 0.73 MB.

The modules in Chidoli have 41 lines more than before, 59 of them in `bodies.chi`, which took the walks out of four others. `compile.c` has 36 more.

## What was kept

All versions were measured again together at the end, 31 runs each. A gain is the difference to the version before, with `--check`, so it has
the noise of two medians: differences below about 0.5 ms say nothing. Memory is the peak of `many`.

| Change | `many` | `one` | What was wrong |
| --- | --- | --- | --- |
| A name knows whether any module declares it | 0.8 ms | 0.8 ms | Each local was looked for among the declarations, and was never there |
| What is not taken in is found when the rows of the facts are made | 1.8 ms | 1.5 ms | A walk over all nodes of its own, older than most others |
| One walk for costs, calls, memory and variables (`bodies.chi`); tokens are counted only for C | 3.7 ms | 3.8 ms | Four walks, and a count of tokens that only the choice of 11.8 needs |
| The values of constant expressions have a list of their own | 3.2 ms, 3.3 MB | 3.2 ms | 16 bytes in each row of the facts for a value that few nodes have |
| The lexer begins where the last file ended | 0.2 ms | −0.2 ms | Each token got its place and its line twice: in its file, then in the program. The lines were counted a second time |
| Generic declarations are looked for once | 1.4 ms | 0.8 ms | The same question about the whole text was asked three times, for three sizes |
| The node around a type is only asked for if there is a type | 0.0 ms | 0.8 ms | `select` and `and` in one line read two nodes for each node |
| The lexer asks for blanks and letters first | 0.9 ms | 0.5 ms | The next byte was read for each byte, and most of the questions before the letters have the answer no |
| **The directory is read once** | 4.2 ms | 0.4 ms | In the C of the host: the entry of each module was looked for from the start of the directory. **With 1,000 modules it was 96 ms, and is 7 now** |
| At most 16,384 heads of pairs, not 65,536 | 1.8 ms, 1.6 MB | 2.3 ms | Two tables of 1 MB were filled at the start. Longer chains cost less than the pages |
| Marks for the types of elements only in structs and unions | 0.7 ms | 0.4 ms | They were made in all functions, where nothing asks for them |
| No hash in a token | −0.3 ms, 2.3 MB | 1.3 ms | It was there "so that nobody reads a name again", but each name is read again anyway, to compare it. Only names need one, and two thirds of the tokens are none |
| A row is changed as a whole where most of its fields change | 1.0 ms | 0.2 ms | See below |

Three rows are not clear gains of time. The lexer that begins where the last file ended, and the node around a type, stay because the source is
simpler so. The hash stays out for the memory.

**The costs are pages, not computing.** About 10 ms of the 72 were the kernel, which gives a page of memory when it is written for the first
time, and more were the writes to it. So the two functions at the top of each profile were the ones that add a row: to the tokens, to
the nodes, to the facts. Each of them does nearly nothing. 4 bytes less in each row of the facts are 1.1 MB, those of a
token 2.2 MB. That is why smaller rows are worth as much as a walk less.

**What grows faster than the input.** 20 kinds of programs were made in two sizes, one twice the other: many functions, a chain
of calls, constants that need each other in both orders, statements, locals, fields, cases, deep blocks, long `else if`, long sums, large arrays, generic
functions with many uses, many modules. Only the modules grew faster, by the directory. All others take at most 2.3 times as long for twice
the size. The program for cases was too small to say anything.

## What was tried and dropped

| Change | Result |
| --- | --- |
| The rows of the facts made declaration by declaration, so that a name is looked up as a name and as a declaration in one walk in place of two | **2.8 ms slower**, though it reads each node once less. The likely reason is that the C compiler no longer puts the function into its loop. It was not followed further |
| An array as an argument has the type of the parameter at once if the elements are the same; before, the type of its slice was made and looked for | It was kept at first, for 1.0 ms. Measured again beside all others it gave 0.2 to 0.7 ms, with six lines more, and was taken back |
| 32,768 heads of pairs | As good as 16,384 in `many`, slower in `one` |
| Large pages for the work block (by a setting of the C library, without a change of the program) | 6 to 8 ms faster, but the peak goes from 44 to 78 MB: each table that is mostly room gets at least 2 MB. Not taken |

Looked at and not tried, since the source would be harder to read for less than 1 ms:

- The import in the facts of a name (`prefix`) in a list of its own: 4 bytes of each row.
- The line of a token found from its place by a search: 4 bytes of each token, but each check in the C asks for a line.
- Numbers for names in place of tokens from the lexer on. It would read each name once less, and the lexer would have to know the table of names.

## What the language made easy

- **Nothing broke.** The changes touched 20 modules, and each that was kept gave the same bytes as before. Moving a field out of a struct is a change that the compiler leads through: each place that
  used it is named. No index was wrong, and if one had been, it would have been a stop with its line, not a wrong answer.
- **Room that is not touched costs nothing.** An arena with lists as large as the limits allow is right and simple, and the time follows from what is used.
  So no list had to grow, and no size had to be guessed.
- The direct form was the fast one in most rows of the table: less walks, smaller rows, no second computing of what is known. No change
  needed a trick.
- The warning about copies (`copy of 44 bytes`) says where a whole row is read.

## What the language made hard

| What | Cost | The form that the language does not allow |
| --- | --- | --- |
| Each `facts.nodes[i].x = …` is a check of its own, and a read of where the list is. With eight of them in a row, for the same `i`, changing a copy was faster | About 1 ms in two functions | `mut fact = facts.nodes[i]`: a name for a place, for a block. What is done now is a copy, changes, and the copy back, which is 44 bytes twice to save 8 checks. Since v0.6.1 a function with a `mut` parameter can do it, but then `facts` cannot be passed beside it (E5009) |
| A flag takes a byte | A row of the facts has 11 flags, 11 of its 44 bytes. As bits, the row would have 36 bytes: 2 MB less, and about 0.6 ms by the numbers above (not tried) | A set of flags: named bits of a `u16`. By hand it is a mask and a shift at each of about 170 places |
| A slice from C cannot be in a struct (38.2) | The source is copied: 2.1 MB of memory. The time was not measured | A struct with a slice that lives as long as the call |
| A slice of a slice cannot be written | Each file is copied once more, so that the lexer sees its end. The profile gives 0.9 ms to the function that does both copies | `scan(source[start..end])` |
| **The size of a row is a number that is written by hand**: `node_capacity(length) * 44` | No time. But each change of a struct needs a second change elsewhere, and nothing says so. If the number is too small, the compiler stops for a large file only. One was wrong before this step: a row for a file had 24 bytes and was counted with 20, which too much room for another table hid | `size_of(Fact)` as a constant |
| Nothing shows where the time goes | No time in the program, but a tool to write first. The functions of the C have names that can be read back, but the C that a build gives to the C compiler has to be caught on the way with a wrapper for `CC`, and the sampling was written for it | An option of `build` that keeps the names and the lines for a profiler |

What the checks of the language cost in all was not measured: a build without them does not exist, and is not wanted.

## Errors, bugs and what is hard to read

- Errors of the official compiler for code that was right: none was noted.
- Bugs: one, in the C, found by review. The directory was read with `scandir`, which does not promise to report an error after some of the
  entries, so a module could have been reported as missing. It is a loop over `readdir` with one sort now. The quadratic search in the directory was older, and
  was found by the programs of two sizes, not by a profile of the large inputs.
- Hard to read: whether a list is filled before a walk needs it. `bodies.chi` does in one walk what four did after each other, so each of the four must not
  need what another one finds later in the same walk. The language has no way to say so, and only the tests check it.

## Proposals

1. **`size_of(T)`** as a constant expression. It is the smallest of them, and it takes away a number that only a reader can check. The sizes are
   defined by the specification already (5.6).
2. A name for a place for a block, or a statement that changes several fields of one place at once: `facts.nodes[i] { bad: false, role: r }`.
   It is shorter to read too.
3. A part of a slice as an argument, as the logs of steps 10 to 12 ask.
4. Flags that take a bit each in a struct.

## Tests

The comparison for each change: `compile` (C, `--check`, and `--library` and `--header` where a file has an export), `format`, `lex` and `parse` on 14,114
programs, 46,877 runs, against the version at the start: the same bytes and the same exit code. They are all official tests, all programs of `test/`, about 7,000
made by the scripts for grids, `src/` itself, and the large inputs. It takes 40 s. At the end the same was done against step 12 with its last
repairs, with its small programs and those at the limits too: 14,860 programs, 48,421 runs.

At the end, on Linux, all on the state with the last repairs of step 12. The runs with GCC of `compile_stack.sh` and `library.sh`, `library.sh` with the sanitizers, `changed.sh -m`, and the
scripts `*_edge.sh` and `parse_forms.sh` of the lexer, the parser and the formatter were made before those repairs were merged:

| Script | Result |
| --- | --- |
| `compile.sh`, with Clang, with GCC, and with Clang and the sanitizers | 5,614 tests each: 3,539 the same, 2,075 not taken in yet, none different |
| `compile_edge.sh` | 17,924 programs, no difference |
| `compile_stack.sh`, with Clang and with GCC | 4,041 files each, no difference |
| `self.sh` | stage 3 is stage 2, and 6,007 files give the same with both stages |
| `changed.sh`, and with `-m` | 568 and 2,314 programs, no difference |
| `library.sh`, with Clang, with GCC, and with the sanitizers; `exports.sh` | 13 libraries each, and 3,833 programs, no difference |
| `lex.sh`, `lex_edge.sh`, `parse.sh`, `parse_edge.sh`, `parse_forms.sh`, `parens.sh`, `parens_edge.sh`, `format.sh`, `format_edge.sh`, `usage.sh` | no difference |
| `attempts.sh`, `writes.sh` | as expected |

On macOS (arm64, Clang): `compile.sh` with the sanitizers, `self.sh`, `changed.sh` and `exports.sh` give the same counts as on Linux, without a difference.

Random programs of the independent checker, on macOS: 700 single files, one different, and 400 programs of several modules, none different. The one is not
from this step: the version before it gives the same. When a call is of a generic function that has the error E4033 for its type
(an unbounded chain of types), the errors in its arguments are not reported, such as E4002 for `f(-1)` with a parameter `u8`. The program is refused all the
same, with one error less. It is repaired in the second half of step 12.

## Not tested

- Time and memory on macOS. All times are from one machine, and another one can have other costs for a page.
- A compiler built with GCC was not measured.
- Directories with very many files that do not belong to the program. They are read and sorted once; before, each module read up to its own entry.
