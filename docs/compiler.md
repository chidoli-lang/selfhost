# Design of the second goal: a compiler for its own source

The second goal is a compiler written in Chidoli that compiles the programs in
`src/`, itself included. Everything it needs beyond the [first
goal](design.md) is new: names, types, the rules for initialization, copies and
borrows, and writing C. At the end the experiment stops and is judged again.

It is still an experiment. It does not replace the official compiler, and its
result is no decision about that.

## Fixed points

| Point | Choice |
| --- | --- |
| Language and compiler | v0.5.0, at commit `19c06c25` of [chidoli-lang/chidoli](https://github.com/chidoli-lang/chidoli) |
| A later compiler | Taken only between two steps. When [#1306](https://github.com/chidoli-lang/chidoli/issues/1306) or [#1307](https://github.com/chidoli-lang/chidoli/issues/1307), which came from the first goal, is part of the official compiler, `src/` is changed to use it, in a pull request of its own that counts the detours before and after |
| Who writes, and what it may read | As in the [first goal](design.md#fixed-points): AI agents, from the specification and the tests, never from the source of the official compiler or interpreter. The generated C of the official compiler is not read either, but for the few lines that `test/parens.sh` prints when two of them differ |
| Review | A second agent that did not write the code reviews each pull request |
| Merging | When the review is answered and all comparisons pass |

## Subset

Each step takes in more of the language, from the source text to a program that
runs, with all the errors that belong to it. The rules for safety are part of the
step that brings what they protect, not a step of their own.

| Step | Taken in |
| --- | --- |
| 5 | One module. Functions with parameters by value, all number types and `bool`, `let` and `var`, assignment, `if`, `for`, `return`, `break`, `continue`, all operators, conversions, `print` of these types, `assert`, `select`, the `wrapping_` and `saturating_` functions, byte literals. Initialization and flow (8.1, 8.3 to 8.6), the stack budget (11.3) |
| 6 | Global constants and their evaluation, distinct types, structs, arrays, `str`; `zeroed`, `filled`, `copy`; `ref` and `mut` parameters; partial initialization (8.2), copies (9) and borrows (8.7) |
| 7 | Unions, `Option`, `Result`, `match`, `?`, `defer`, the `checked_` functions |
| 8 | Arenas, slices, lists, pools and handles; `copy_string`, `is_utf8`; views that must not leave their arena (9.6 and others), rows held by a loop (8.8) |
| 9 | Modules, exported functions and libraries. Then the compiler compiles `src/`. How it gets the imported files and tells a library from a program is decided at the start of this step |
| 10 | A judgement |

Not taken in: generic functions and types, maps, lanes, vectors and the functions of
section 22, columns, resources, external functions, `clock_ns`, saves, bytes, attempts, `@noalloc`, recording and
replaying, and leaving out proved checks (30). `src/` uses none of these. A step may
move a feature to a later one, and says so here.

## What the program does

`out/compile <file>` writes to standard output, and its exit code says what:

| Exit code | Output |
| --- | --- |
| 0 | C, that the flags of 14.9 build into the program |
| 1 | The errors, one line `error <code> <line> <column>` for each, in the order of section 17, then `more <n>` if 17.3 asks for it |
| 2 | Nothing; a usage error, or a file that cannot be read |
| 3 | One line `unsupported <line> <column> <feature>`: the first place that uses something not taken in yet, and its name, such as `struct` |
| 4 | Nothing; the compiler itself stopped or got no memory. This always counts as different |

An error in an imported file will need the name of that file too, from step 9.

**Errors of phases 1 to 3 come first**, as always. Then a file with anything
unsupported in it gives only `unsupported`, whatever else is wrong. So "not done yet"
is never mistaken for a right or a wrong answer, and the number of such files is the
measure of what is missing. A list of all features by step says which of them may still
be `unsupported`. One of a step that is done counts as different.

The C follows the *behavior* of section 14, not its text: the same output, stops and exit
codes. Its shape is free. These parts are not taken over: the check of real frames
(11.8), `--sanitize`, `--emit-c`, `#line`, and the virtual clock.

## Comparison with the official compiler

1. **Every test file** of the official conformance suite, by its header (15.2): the errors
   with code and place, or the output and the stop of the program that was built. The words
   of messages and the help lines (13.5) are not compared.
   Files with modules are compared from step 9. Three numbers are recorded: the same,
   unsupported (by feature), different.
2. **Random programs**, right and wrong, compared with the official compiler itself.
   They are made by a program that its author, another agent, wrote from the specification
   and without reading `src/`. The same three numbers are recorded. Where a declaration has
   several errors of phase 4 or 5, 13.3 leaves open which one is reported. Such programs are
   counted apart.
3. **The generated C** is also built with the sanitizers for undefined behavior and for
   addresses, and with GCC. A program that gives the right output by luck shows itself there.
4. **The compiled compiler** (step 9): `out/compile`, built by itself, must write the same bytes
   for every input as the one built by the official compiler. And the formatter built by it
   must pass all comparisons of the first goal.

"Different" must be 0 before a merge, but for a file whose test is in doubt; that is
written down with the reason. A file must not go back from "the same" to "unsupported".

A compiler that accepts a wrong program looks as if it worked. So the tests that expect an
error count as much as those that run, and each step says how many of each there were.

## Shape

```text
tokens, tree -> names -> types -> constants -> flow -> costs -> C
```

The lexer and the parser stay as they are. Each arrow is a module, and what one finds is
kept beside the tree: a slice with one entry for each node, or a pool. The tree itself is
not changed. The first author decides the details and writes them below.

## What is recorded

As in the [first goal](design.md#what-is-recorded), one file for each step in
[`log/`](../log/README.md). These questions are new:

- What does Chidoli lack for tables of names and types? The first goal needed neither.
- Which errors in our own code did the rules of the language find?
- How long does the generated C take to build, and how fast is it, against that of the
  official compiler?
- How much time and memory does checking take for each line?
