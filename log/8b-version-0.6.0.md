# Between steps 8 and 9: version 0.6.0

2027-01-01, compiler v0.6.0 (`7c284a9f`), Claude Opus 5.6. Section 37 of the specification: `drop f(x)`, `Result[E]`, `Ok` alone,
`?` without a value, and `if e is Some(x) {`. Two proposals of [the judgement](4-judgement.md) are behind it. The compiler
learned the new forms, `src/` uses them, and this log counts what that changed. The author had written none of the steps before and
had not seen that work.

The work began at 06:05, and the first code was written at 06:09. The syntax was committed at 06:29, the checks and the C at 06:58,
the changed `src/` at 07:06. This log was finished at 08:02; only the closing tests, and the repairs after a review, came after it. There were no pauses.

| Part | Time |
| --- | --- |
| Reading and design before the first code | 4 minutes |
| Writing, each part with its first tests: syntax 20, checks and C 2 until the first build | 22 minutes |
| Testing and repairs, the change of `src/`, trials, documents | 91 minutes, of them about 4 for the change of `src/` |

Reading while writing is not measured apart. The time for writing the checks is short because most rules had a place already;
see "Hard to read" for those that had not.

## The detours before and after

"Before" is `src/` at the end of step 8, "after" is `src/` now. Each number comes from a command below.

| Detour | Before | After | What got better, what did not |
| --- | --- | --- | --- |
| A `let` that nobody reads | 78: 28 `insert`, 21 `expect`, 9 `leave`, 20 others | 0 | 60 are a `drop` now, 18 a call with a `?` alone (one more came with the new syntax). The number of lines is the same: each of these lines stays a line. A reader sees at once that nobody needs the value. One of the 78 was a real leftover, an unused local in `emit.chi`; it had looked like the 77 others and was found only by this count |
| A `Result` whose value has no meaning | 7 functions | 0 | They are `Result[Fault]` and end with `return Ok`. `lexer.scan` gave the number of tokens, which no caller used. `expect` and `parse_list` still give a value, because some callers need it, so the others write `drop expect(…)?` |
| A `match` with an empty arm | 6 | 0 | 4 were `Some(x) {}`, 2 were `None {}` |
| A `match` where an `is` is shorter | 2 | 0 | Both in `constants.chi`, with `None { return stop }`. The unsigned one had a second `return stop` inside |
| `match` in all | 15 | 7 | The 7 need both cases |
| `parser.nothing`, -1 for no row, in lines of code | 322 | 324 | Not changed, see below. The new checks brought new lines with it, one search lost its lines |
| Lines of the changed parts | – | 16 fewer in the commit that changed `src/`, and 30 fewer without `check.chi`, where a repair is in the same commit | 9 `is`, 60 `drop`, 7 `Result[E]` |
| Lines of `src/` | 14,035 | 14,285 | The new checks, syntax and C need more than the new forms save |

So the forms help a reader more than they shorten. `drop` and `Result[E]` were the direct form in every place. `is` was the direct
form in 9 places, fewer than hoped: only 15 `match` were in `src/`, because it avoids `Option` in tables.

What is still missing, each seen in `src/`:

- **`else` after `is`.** `check_patterns` has to note a wrong pattern and go on with the next one. With an `Option` this
  needs a `match` with two arms, so the number -1 stayed.
- **Leaving when there is none.** 10 of the 36 `if x == nothing {` only leave: `return`, `break` or `continue`. The code after
  them needs the row. `if e is None { return … }` does not give the payload to the code after it. Only `?` does, and only if the function
  has a fitting result.
- **`and` with `is`, and `is Some` without a name.** 66 lines ask for `nothing` in a larger condition. With `is` this is one `if` in another, or
  a payload that nobody reads, which is the first detour again in a new place.
- **A loop with `is`.** 52 loops are `for child != nothing {`.
- **`==` for an `Option`.** Two rows that may be missing are compared at some places.

### Should `parser.nothing` become an `Option`?

Tried, and the answer is **no for what is stored, yes for a search**.

| Trial | Lines | Time of `out/compile` | Memory |
| --- | --- | --- | --- |
| `Name.local`, `Name.declaration` and the result of `next_needed` as `Option[i32]`, in 7 files | +63 −41 | 88.3 → 88.0 ms, 84.2 → 83.7 ms | The same |
| The three links of a node as `Option`: only their 12 more bytes in `Node` (28 → 40), without the code | – | 89.9 → 92.2 ms, 86.2 → 90.8 ms | 78.4 → 82.7 MB, 77.7 → 81.7 MB |

The two times are for the two inputs of "Speed and memory", medians of 31 runs. The first trial gave the same results in all
tests that were run with it, but it was not better to read:

- Most places know from the kind of a node, or from an earlier check, that the row is there. With an `Option` these need an unpacking, so
  a function `declaration_of` came back that gives -1 for `None`. The next table counts such places for the links of a node.
- The missing forms above made nested `if`s.
- One place became better: the search for the next declaration that a constant needs, whose only caller asks at once. This one was kept
  (`next_needed` in `order.chi`, 1 line less).

How the three links of a node are read. "Through a local" is a read that goes into a local which the same function compares with `nothing`:

| Link | Reads | Compared at once | Through a local | Of these, the local of a loop | Neither |
| --- | --- | --- | --- | --- | --- |
| `child` | 315 | 26 | 26 | 19 | 263 |
| `next` | 133 | 5 | 48 | 39 | 80 |
| `parent` | 45 | 1 | 8 | 4 | 36 |

A link that is given to a function which asks there is under "neither", so the number of those that ask is a little too small.

What rests on what:

- For `child` and `parent` the count speaks against an `Option`: five of six reads, and four of five, do not ask.
- For `next` it does not: two of five reads ask. There the reason is another one: most of those that ask belong to a loop, and `is` has no form for a
  loop, so each would become a `for` with a `match` or an `if` in it.
- The measured cost, about 4 MB and 2 to 5 % of the time, is for all three links together and comes from larger rows alone. No code with links as `Option` was
  written, so its lines and its time are not known. The time is near the noise of the machine; the memory is not.
- For the two fields of a name the trial was real: 22 lines more, no gain and no loss in time.

So the answer stays "no" for now. For `child`, `parent` and the names it rests on how they are read. For `next` it rests on the missing
loop and on the memory; if the language gets such a loop, `next` should be tried again. An `Option` is right for the result of a
function that searches and whose callers all ask at once.

### The commands

`unread.awk`, for each file `awk -f unread.awk <file>`; the lines of all files are the count:

```awk
# Names of `let` in functions that nothing reads: up to the next `let` with the same name.
function flush(  i, j, n) {
    for (i = 1; i <= lets; i++) {
        n = 0
        for (j = at[i] + 1; j <= rows; j++) {
            line = text[j]
            again = sub("^ +let " name[i] " = ", "", line)
            if (line ~ "(^|[^a-z_0-9.]|[.][.])" name[i] "([^a-z_0-9]|$)") n++
            if (again) break
        }
        if (n == 0) print FILENAME ":" where[i] ": " text[at[i]]
    }
    lets = rows = 0
}
/^(pub )?fn / { flush() }
{ text[++rows] = $0; sub(/\/\/.*/, "", text[rows]) }
/^ +let [a-z_0-9]+ = / { name[++lets] = $2; at[lets] = rows; where[lets] = FNR }
/^}/ { flush() }
```

```sh
grep -hE '(^|[^a-z_])(parser\.)?nothing\b' src/*.chi | grep -vE '^ *//' | wc -l            # lines with nothing
grep -hE '^ *drop ' src/*.chi | wc -l                                                      # drop
grep -hoE '^ +[a-z_.]+\(.*\)\?$' src/*.chi | wc -l                                         # f(x)? alone
grep -hE ' is (Some|None)' src/*.chi | grep -v '//' | wc -l                                # is
grep -hE '^ *match ' src/*.chi | wc -l                                                     # match
grep -hE '^ *(Some\(.*\)|None|Ok\(.*\)|Err\(.*\)) \{\}' src/*.chi | wc -l                  # empty arms, one line each
grep -hE 'Result\[[A-Za-z.]*\]' src/*.chi | grep -v '^ *//' | wc -l                        # Result[E]
grep -hE '^ *(\} else )?if [^ ]+ == (parser\.)?nothing \{' src/*.chi | wc -l               # asks for no row
grep -hA1 -E '^ *if [^ ]+ == (parser\.)?nothing \{' src/*.chi | grep -cE '^ *(return|break|continue)'   # and leaves
grep -hE '\b(and|or|not) .*nothing|nothing (and|or)\b' src/*.chi | grep -vE '^ *//' | wc -l    # in a larger condition
grep -hE '^ *for .*nothing' src/*.chi | wc -l                                              # loops
cat src/*.chi | awk -v link=child -f links.awk                                              # or next, parent
```

`links.awk`:

```awk
# How the links of a node are read, for link=child, next or parent: directly compared with `nothing`, through a
# local that the same function compares with it, or neither. A write `x.child = v` is counted apart.
function flush(  i, line, rest, name, n, k) {
    for (i = 1; i <= rows; i++) {
        line = text[i]
        n = gsub("[.]" link "([^a-z_0-9(]|$)", "&", line)
        if (n == 0) continue
        if (line ~ "[.]" link " [-+]?= ") { writes++; n-- }
        k = gsub("[.]" link " (==|!=) (parser[.])?nothing", "&", line)
        direct += k; n -= k
        name = ""
        if (line ~ "^ *((let|var) )?[a-z_0-9]+ = .*[.]" link "$" && n == 1) {
            name = line; sub(/ = .*/, "", name); sub(/^ *((let|var) )?/, "", name)
        }
        if (name != "" && body ~ "(^|[^a-z_0-9.])" name " (==|!=) (parser[.])?nothing") {
            passed++; n--
            if (body ~ "\n *for ([^\n]* )?" name " != (parser[.])?nothing") loops++
        }
        other += n
    }
    rows = 0; body = ""
}
{ sub(/ *\/\/.*/, "") }
# Fields with this name in other structs: chains of pairs, names and marks, and the state of the layout.
{ $0 = $0 " "; while (match($0, /((^|[^a-z_])(s|pair|name)|(pairs|marks)[.]rows[[][^.]*[]]|head_of[(][^)]*[)][]])[.]next[^a-z_0-9]/)) $0 = substr($0, 1, RSTART + RLENGTH - 6) "other" substr($0, RSTART + RLENGTH - 1); sub(/ $/, "") }
/^(pub )?fn / { flush() }
{ text[++rows] = $0; body = body "\n" $0 }
END { flush(); printf "%s: reads %d, direct %d, through a local %d, of them of a loop %d, neither %d; writes %d\n", link, direct + passed + other, direct, passed, loops, other, writes }
```

An unread `let` is one that nothing reads before the next `let` of the same name in the function. A first version of the
script did not know this and missed 5. The compiler itself says nothing about an unread local, so such a script is the only way
to find one.

## Counts

| File | Lines | In step 8 | What changed |
| --- | --- | --- | --- |
| `expressions.chi` | 1,881 | 1,855 | `Ok` alone, `Result[E]`, `?` without a value |
| `parser.chi` | 1,587 | 1,509 | The syntax |
| `emit.chi` | 1,404 | 1,367 | `is`, `?` without a value |
| `lexer.chi` | 1,057 | 1,063 | Two words; its `match` are gone |
| `declarations.chi` | 785 | 782 | `Result[E]` |
| `types.chi` | 742 | 732 | Which types must not be lost |
| `check.chi` | 660 | 553 | `drop`, `?` as a statement, `is`; its patterns are shared with `match` |
| `flow.chi` | 540 | 536 | `is` |
| `runtime.chi` | 527 | 525 | The copy of a text |
| `constants.chi` | 393 | 402 | Two `match` less |
| `numbers.chi` | 383 | 386 | One `match` less |
| `values.chi` | 354 | 354 | Small changes |
| `parse_main.chi` | 325 | 323 | Small changes |
| `order.chi` | 291 | 292 | A search gives an `Option` |
| All others, without a change in their length | 3,356 | 3,356 | `drop` in places |
| All of `src/` | 14,285 | 14,035 | |

Runs of `chidoli check` on the source of the compiler: 21, trials included: 17 until the trials ended, 4 after them. Two were refused:
E4007 for an `Ok(count)` in a function that had become a `Result[Fault]`, and E4008 for the order of the fields in a trial.

The tests of `.tools/tests` with `test/compile.sh`:

| Result | Files | The compiler of step 8 with the tests of v0.6.0 |
| --- | --- | --- |
| The same | 2,673: 1,663 with errors, 409 that stop, 601 that run to the end | 2,547 |
| Unsupported | 2,701 | 2,643 |
| Different | 0 | 184 |

Of the 207 files of section 37, 134 are the same and 73 unsupported: attempts, functions with type parameters, resources, modules. No
file went back from "the same". `test/compile.txt` grew by 148 files.

More comparisons, all with the official compiler as the judge:

| What | Number | Differences at the last run |
| --- | --- | --- |
| `test/compile.sh --sanitize` | 5,374 files | 0 |
| `test/parse_forms.sh`: the forms of section 37 in a complete grid, only their syntax | 27,144 programs | 0 |
| `test/grids_lost.sh`: each operand of `is` and `drop`, each kind of type, in each place | about 3,150 programs, 156 of them run with sanitizers | 0 |
| All of `test/compile_edge.sh`, with these grids, stops, and frames to the byte | 4,253 programs after the review, 4,251 before | 0 |
| `test/compile_stack.sh`, with a new shape for the forms of section 37 | 763 programs, twenty of the new shape | 0 over the limit |
| `test/changed.sh`: tests in which one word was changed | 5,328 programs when `src/` was changed, 444 at the end | 0 |
| `test/parse_edge.sh`, `test/format_edge.sh` | 12,694 and 5,900 when the syntax was done, 6,694 and 5,900 at the end | 0 |

## Wrong versions of the compiler

42 versions, each with one change in the new code, were built one at a time.

| | Number |
| --- | --- |
| Caught by the official tests | 38 |
| Caught by the tests of this repository | 38, the same ones: 7 of the parser only by `test/parse_forms.sh`, 31 by `test/compile_edge.sh` |
| Not caught | 4 |

The four that no test caught change no result, as far as a reading of them shows:

- After an E4040 the block is not checked, or the payload keeps its old type. The function has its one error by then.
- In `flow.chi` a `drop` is read up to itself and not up to its call. It has nothing more to read.
- In `flow.chi` the pattern of an `is` is taken for a block, and the block for an `else`. An empty block leaves the same sets as the way past an `if`.
  Two other wrong versions of this place, without the way past it and without the block, were caught.

For 10 of the 38 only one official test failed, so each of these tests carries its rule alone. The first change to the frame cost of `is` showed in 1 of 7
official tests that were built, and in 9 of 40 of this repository. One version made a program run for ever; the script for
the wrong versions had no limit for that.

## Errors for code that was right

None in `src/`. In test programs, twice E5009: `set(mut p, handle_at(p, 0), 7)`, and `half(mut calls, half(mut calls, n)?)`. Each
argument is finished before the call begins, but exclusive access is decided for the whole statement, as steps 6 and 8 noted.

## Bugs

| Bug | Found by |
| --- | --- |
| The new check of a `drop` was also called for `break` and `continue`, and stopped the compiler with an index out of bounds | The official tests: 35 files |
| `None(v)` for a type that must not be lost: E4007 in place of E4039. 13.3 allows either, but the places can be compared only if it is the same | The grid of `drop` and `is`; no official test |
| A second arm for a case, with a wrong payload: E4007 in place of E4025. Older than this step, and 13.3 allows either | Changed test files |

Mistakes in tests, which would have hidden bugs:

- In the first grids an error of an early phase in one function hid those of later phases in all others. An error of phases 1 to 3 hides
  everything, and any error hides those of phase 6. The programs are now separate by phase, and `test/compile_edge.sh` rejects a grid
  program with a syntax error.
- A small program of an earlier step had `Result[i32]` for the error of the missing second type. In v0.6.0 it is right, so
  the program tested nothing. The script noticed it by itself: a program with only E3006 is a difference.

## Independent checks and review

Another agent reviewed this step and compared about 14,000 programs of its own with the official compiler. No wrong program was accepted, no right one
rejected, and no output and no C was wrong. All that it found was in the tests and in this log. The repairs were made from 08:34 to 08:42; `src/` did not change.

- **Two programs with one name.** `test/compile_edge.sh` wrote `is_after_else.chi` twice, so the long one, with 5,000 `else if`, never ran. The same change
  had replaced `matches_126`, 126 `match` in each other, a test of step 7, and this log did not say so. Both run now. The script fails if any two programs get the same
  name, also those from the grids and the lists.
- **Small programs that tested nothing.** In `v6_types_with_one_error` a global `n` and parameters `n` gave E3002 in four functions, which hid
  `r == r`, `zeroed()`, a wrong `Result` and `r.len`. In `v6_the_name_in_the_block` a function was called that did not exist. A script then
  listed each function of the new programs whose only error is E3001 or E3002. It found one more kind: the grid of `drop` and `is` used `min(1, 2)`, which the
  language does not have, in 223 functions. They were meant for a built-in function with a plain value, and call `saturating_add` now. After the repair both compilers still agree
  on all of them.
- **Wrong numbers in this log.** The lines that ask for `nothing` in a larger condition were 108, because the pattern also found the `or` in `for`; they are 66. The
  reads of links that ask were 26 of 316, 6 of 149 and 1 of 47, because reads through a local were missed, and writes and fields of other structs with
  the same name were counted. The reason given for `parser.nothing` is now a different one for `next`.
- **Wrong statements in this log.** Two about the specification of `drop` and about the two `match` in `constants.chi`; both are corrected above.

These are the mistakes that the logs of the steps before warned of: a test that does not test its subject passes in silence. The checks of
the author looked for errors of syntax and for programs with only E3006, not for this.

**A break of the rules, without effect.** While it waited for a test, the author used a file pattern that was too wide and saw about 2 KB of the output of another agent's task,
the beginning of a test script of this repository. It used nothing of it and reported it itself. The same happened in step 8, so the instructions for the next steps forbid that folder by name.

## Hard to read

- `failure == type_none` meant "an `Option`" in `with_brackets`, and `element == type_none` had no meaning. A `Result[E]` turned that around. Nothing
  in the types said that these two numbers together are one of three forms.
- In `check_block` the last `else` meant "`break` or `continue`" without saying so. This was the first bug above.
- The difference between a type that has failed and one that is unknown in `expressions.chi`. The table in `docs/compiler.md` explains it, and
  without it the rules for `Ok` alone would have been a guess.
- Easy: the parser, and the C. `is` fitted into the facts of a pattern, `Result[E]` into those of a case without a payload.

## Findings about the specification and the official compiler

- 37.2 says that what stands after the expression changes nothing, and that a syntax error in it is the only error. For `drop a[0](1)` and
  `drop a?[0]` the specification decides: 3.2 and 3.20 name both as E2001, at the `(` and at the `[`. `a? ?` and `a? 1` follow from 3.20 in the same way. What
  stays open is `drop (a)(1)`: the official compiler gives E2011, but by 3.2 a call of something that is no name is E2001. The grid of
  `test/parse_forms.sh` found it.
- `if e is None(v) {` for a type that must not be lost is E4039 and E4007 at the same token. 13.3 allows both. The official order, E4039, was taken.
- No difference was found that is an error of the official compiler.

## Speed and memory

Apple M5, macOS 27.2.1, processor time, two files of 1.99 MB, `numbers` with much arithmetic and `pools` with many pools. Medians of 101 runs, in turns. Other work ran on the machine; an earlier
measurement with 21 runs, just before these, gave medians up to 40 % higher for both, so only the comparison counts.

| Input | Before | After |
| --- | --- | --- |
| `numbers` | 86.7 ms, 78.4 MB | 86.9 ms, 78.4 MB |
| `pools` | 85.0 ms, 77.7 MB | 85.1 ms, 77.7 MB |

"Before" is the compiler of step 8, built by the same v0.6.0. The two differ by 0.2 %, less than from run to run. So the new forms cost
nothing and save nothing.

The empty text in `chd_copy_string` (`-Wnonnull` of GCC 15) is asked for with its own length and address now, not with those of the copy.
There was no GCC here, so that the warning is gone was not seen.

## Not tested

- Everything with GCC and on another machine.
- Attempts with the new forms (37.6), type parameters (37.1), resources and modules are `unsupported`.
- A random generator of whole programs does not draw the new forms yet. The grids are complete only for small forms: one `is` or `drop`, sometimes two.
- The two trials for `Option` were measured with two inputs on one machine.
