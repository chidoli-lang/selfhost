# Design of the second goal: a compiler for its own source

The second goal is a compiler written in Chidoli that compiles the programs in
`src/`, itself included. Everything it needs beyond the [first
goal](design.md) is new: names, types, the rules for initialization, copies and
borrows, and writing C. All steps are done, and the result is [judged](../log/10-judgement.md).

It is still an experiment. It does not replace the official compiler, and its
result is no decision about that.

## Fixed points

| Point | Choice |
| --- | --- |
| Language and compiler | v0.6.1, at commit `0594475b` of [chidoli-lang/chidoli](https://github.com/chidoli-lang/chidoli), where it was accepted. Step 11, the first half of step 12 and the step for speed had commit `ef745685`, before that. Step 10 had v0.6.0 at commit `a2ddf803`, where that was accepted; the move to v0.6.0 and step 9 had commit `7c284a9f`, before that. Steps 5 to 8 were written with v0.5.0, at commit `19c06c25` |
| A later compiler | Taken only between two steps. When [#1306](https://github.com/chidoli-lang/chidoli/issues/1306) or [#1307](https://github.com/chidoli-lang/chidoli/issues/1307), which came from the first goal, is part of the official compiler, `src/` is changed to use it, in a pull request of its own that counts the detours before and after. Both are in v0.6.0; the count is in [the log](../log/8b-version-0.6.0.md). Lists and slices as fields came with v0.6.1 in the same way, with [their count](../log/11-version-0.6.1.md) |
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
| 6 | Global constants and their evaluation, distinct types, structs, arrays, `str`; `zeroed`, `filled`, `copy`; `ref` and `mut` parameters; partial initialization (8.2), copies (9) and borrows (8.7). `ref` and `mut` of a slice come with the slices, in step 8. A struct with a pool in it too; one with a list or a slice came with step 11 |
| 7 | Unions, `Option`, `Result`, `match`, `?`, `defer`, `ok_or`, the `checked_` functions. Payloads that are handles, and functions such as `get` that give an `Option`, come with step 8 (a slice as a payload is an error, E4020); `module.Union.Case` with step 9 |
| 8 | Arenas, slices, lists, pools and handles; structs with a pool, their literals and `b.rows` (20); the functions of 10.5 to 10.7 and 10.10; `is_utf8`; views that must not leave their arena (9.6 and others), rows held by a loop (8.8). `get`, `remove` and `clear` have no form for maps, and `alloc_zeroed` and `alloc_filled` none for columns: both are not taken in |
| After 8 | Section 37 of v0.6.0: `drop f(x)`, `Result[E]`, `Ok` alone, `?` without a value, `if e is Some(x) {`. Not with what is not taken in: attempts (37.6), type parameters (37.1), resources; with modules in step 9 |
| 9 | Modules, exported functions and libraries. Then the compiler compiles `src/`. The sections "Several files", "What the program does" and "Functions that become parts of others" say what was decided at the start. |
| After 9 | The mark `@noalloc` (29), also before an exported function. Before an external function it stays `unsupported`, as that is |
| 10 | [A judgement](../log/10-judgement.md) |
| 11 | v0.6.1: lists and slices as fields of a struct (38), also in worlds (38.7), and the texts that it settled: what has no type (13.3, 17.2), the new rule for inlining (11.8). Not in saves (38.5), attempts (38.6), maps and columns, which are not taken in |
| 12, first half | Generic functions, structs and unions (24), also with managed structs, `drop` (37.1), `@noalloc`, and beside exports. `Vec2`, `Vec3`, `Vec4` with their operators and swizzles, `dot`, `cross` and `sqrt` for numbers (22) |

Not taken in: maps, columns, lanes with their form of `sqrt`, resources, external functions, `clock_ns`, saves, bytes, attempts,
recording and replaying, and leaving out proved checks (30). `src/` uses none of these. A step may
move a feature to a later one, and says so here.

## What the program does

`out/compile [--library | --header | --check] <file>` writes to standard output. Without an option it makes a program,
as `chidoli build` does, and a file without a `main` is an error. The file alone does not say what is wanted: one with
exports and a `main` can become both (35.4).

| Option | Like | Result |
| --- | --- | --- |
| none | `build` | The C of a program |
| `--library` | `build --library` | The C of a library. Without an export it is E3013 |
| `--header` | `check --c-header` | The C header |
| `--check` | `check` | Only the errors. A file with exports needs no `main` |

The exit code says what was written:

| Exit code | Output |
| --- | --- |
| 0 | The C, that the flags of 14.9 build into the program or the library; the header; or nothing for `--check` |
| 1 | The errors, one line `error <code> <line> <column>` for each, in the order of section 17, then `more <n>` if 17.3 asks for it |
| 2 | Nothing; a usage error, or a file that cannot be read |
| 3 | One line `unsupported <line> <column> <feature>`: the first place that uses something not taken in yet, and its name, such as `struct` |
| 4 | Nothing; the compiler itself stopped or got no memory. This always counts as different |

An error in an imported file has the name of that file after the column, as the headers of the tests write it (15.2):
`error E3001 4 9 table.chi`. So has `unsupported`. Nothing stands there for the main module.

**Errors of phases 1 to 3 come first**, as always. Then a file with anything
unsupported in it gives only `unsupported`, whatever else is wrong. So "not done yet"
is never mistaken for a right or a wrong answer, and the number of such files is the
measure of what is missing. A list of all features by step says which of them may still
be `unsupported`. One of a step that is done counts as different.

The C follows the *behavior* of section 14, not its text: the same output, stops and exit
codes. Its shape is free. These parts are not taken over: `--sanitize`, `--emit-c`, `#line`, and the virtual clock.

### Several files

The part in Chidoli gets only memory. It cannot open a file, and a library has no way to ask C for something in the
middle of a call. So the host program (`src/compile.c`) has the loop over the files of 23.3, and Chidoli says after
each one which others are needed:

1. The host reads the main module into one buffer.
2. It asks for the length of the **head** of the file that was added last, with `compile_head_length`: all lines before
   the first one that is no import and no comment. All imports of a right file stand there (23.1).
3. It calls `compile_next`, which reads only this head. Then the modules that this file imports, and that no file before
   it imports, are at the end of a list: each with the place of its name in the text.
4. For the next one in the list the host looks for the entry `name.chi` in the directory of the main module, and adds
   the file to the buffer. It reads the directory once, at the first import. The entries are compared byte for byte, because a file system that does not see letter case would
   open `A.chi` for `import a`. If there is none, the length of this row becomes -1, which is no error yet (E3008
   belongs to phase 4). Back to 2, until the list ends.
5. It calls `compile_run` with the whole text and the list. Only this call reads whole files, each one once, in the order
   of the list, and it stops at the first one with an error of phases 1 to 3.
   The text goes into a world that the host opened before, and the host takes it out of there a part at a time.

Everything about the language stays in Chidoli: what a name may be, what was imported already, the order and the limits.
The host knows only files. `src/modules.chi` holds the list.

**One text.** All files stand in one buffer, one after the other in this order, and their tokens, nodes and
declarations in one list each. A token keeps its place in the whole text and its line counted from the first file:
the lexer gets what stands before a file (`lexer.Before`), and gives the same for the next one.
Only what writes a place turns the line into a file and a line in it. So "the order of the files" is the order of the
rows everywhere, and no later pass has a loop over files.

**Each file is read once**, except for its head. A call gets its memory from the work block, and nothing in it lives on to
the next call, so a file that is read before the last one is known must be read again. The head is read in the same way as a
file, by the same lexer and parser: no token goes over the end of a line, so they find there what they find in the whole file.

**The order of errors** is that of 23.3, also though files are opened now before the ones in front of them are checked:

- Errors in a head say nothing while the files are looked for. `compile_run` finds them again, in their place in the order.
- A file with an error may bring others into the list. They come after it, so nobody sees them.
- A file that cannot be read ends the search, and the host only notes it. `compile_run` looks for errors in the files before it
  (the purpose `for_reading`). Without one, the host prints what it noted.
- The place of an import that is one module too many is noted in the row of its file, because an error of the
  lexer in this file goes before it, and one of the parser after it.
- When the buffer is full, every file after that is empty. They come after the one that is too large, which has the error.

What this brought is in the [log](../log/9b-one-reading.md).

## Comparison with the official compiler

1. **Every test file** of the official conformance suite, by its header (15.2): the errors
   with code and place, or the output and the stop of the program that was built. The words
   of messages and the help lines (13.5) are not compared.
   Three numbers are recorded: the same,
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
tokens, tree -> names -> types -> constants -> costs and calls -> flow -> inlining -> C
```

The lexer and the parser stay as they are. Each arrow is a module or a few, and what one finds is
kept beside the tree, in lists with one row for each node, name, type or declaration. The tree itself is
not changed. The details are below.

## Data

| What | Choice | Reason |
| --- | --- | --- |
| The tree | `parser.Tree` has the source, the tokens, the comments and the nodes, and is one parameter. The source in it is a copy of what the host gives | All that read a node read its token and its name too. Before v0.6.1 they were three parameters, in up to 240 heads. A slice that is a field is made for it by `alloc_zeroed` or `alloc_filled` (38.2), so the bytes of C cannot be one. The copy costs as many bytes as the source has |
| Tables | Lists. A slice where the length is known and all rows are there from the start, such as the heads of chains. No pools | No row is ever removed, and nothing keeps a handle. A pool costs 12 bytes more for each row, and `insert` gives a handle that has to be dropped. The [log](../log/11-version-0.6.1.md) has the numbers |
| The text | One `List[u8]`. For C it is a world with this list in it, which copies the bytes out a part at a time | `append` replaces a slice, a counter and the two parameters for them in every function that writes. A list cannot be a parameter of an exported function (35.2), a struct with one can |
| Names of modules | A declaration is looked up by its module and its name, in the table of pairs that also finds fields and array types. A name without a module before it is asked for in the module where it stands. What `m` is in `m.x` is the import with this name, whose row knows its module | One table, and one question for both forms. A list of names for each module would be a list of lists, which does not exist |
| Types that are not visible | Each type has a bit for "has a struct, a union or a distinct type in it that is not `pub`", taken over from its parts when its row is made | E3011 is then one question at each visible place, however deep the type is |
| Names | Each name gets a number when it is first seen. A list of names, in chains by their hash. The heads of the chains are a slice of at most 65,536 rows. The hash is computed each time a name is looked up, which can be more than once for a node; until step 12 each token had one. A name knows whether any module declares it, so a local is not looked for among the declarations. The names of the language have fixed numbers | A string cannot be stored in a struct or be a key of a map. Two numbers are compared at once, and a constant such as `name_print` can be used in a condition |
| Visible locals | Each name has one field: the declaration that is visible now, or none. The end of a block takes its names away | No two visible locals can have the same name (4.4), so no stack of blocks is needed |
| Types | A distinct `i32`, the row of a table. The primitive types and `str` have the first rows, in the order of their names; each struct, distinct type and different array type has one more. A row has the form, the element or base type, the length, size, alignment, depth, and whether the type needs `copy` | Two types are the same if their numbers are. An array type is looked up by element and length before it gets a row. A size, a length or the need for `copy` can be unknown (13.3), so "surely different" is a question to the table |
| Unions | A union is a type like a struct: its cases are in the table of the fields, each with the type of its payload or none. `Option` and `Result` are types of their own form with the types in the brackets in their row, and no cases in the table. One function gives the payload of case `n` for all three, another the number of a case by its name | Layout, size, depth, the need for `copy` and the C type are then found in one place. `Option[i32]` is written often, and its cases are always the same |
| Types in brackets | `Option[T]` and `Result[T, E]` are looked up by the two types in the same table of pairs as arrays and fields. A type is walked without calls | Two types are the same if their numbers are. They can be as deep as the file |
| Second names | `Union.Case` and a pattern have two or three names, but a node of the tree has one. The number of the case is a fact of its own. A pattern declares its payload, so its number is that of the payload, and it is the node of a local like a `let` | Everything that asks for a local, such as costs, borrows and the C, then needs no new case |
| Fields | One list for the fields of all structs, those of one struct together. A table from two numbers, here a type and a name, to a row; the same table finds the array types | 65,536 fields and as many uses of the last one must not take the time of their product |
| Order of declarations | Constants and structs are a graph: what a constant names, what a struct contains, and the constants in the lengths of its arrays. A walk without calls puts each one after those it needs, and finds the cycles. A second walk along the structs alone finds those of 5.4 | The names decide, as they are written (6.10). A chain can be as long as the file |
| Constant values | Only numbers and `bool` are computed: 64 bits for whole numbers, an `f64` for floats, in the row of the node. The value of an array or a struct is its expression, which stays in the tree | Nothing in a constant expression can take a struct or an array apart (6.9), so its parts are never looked up. 16 MiB of `filled(1)` take no memory |
| Places | A place is a chain in the tree: a name, then fields and indices up to the node that is used. Each node knows its role: used as a value, only passed through, target, or borrowed | One walk up or down this chain answers all questions: is it a place, may it be changed, is it read, what does it cost, how is it written in C. Only its last node is ever read |
| Borrows | For each statement with a `mut`, its places are put into a tree of steps: a field, or an index, which is always the same one. A `mut` argument is wrong if another place ends above it, or goes through it or below | A statement can have 100,000 `mut` arguments. Comparing each with each would take hours |
| `Facts` | Types, fields and the table of pairs are lists side by side in it, not structs with a list each | A struct with a list, a slice or a pool in it cannot be a field of another struct (E4020) |
| Limits of constants | The declarations are checked once as if no name were doubtful, again if the constants pass 64 MiB, and again with the doubtful names. The limit is found anew each time | After the limit only constants that the length of an array needs are worked out. Which these are depends on the errors, and the sizes depend on what is doubtful (17.2) |
| Facts about nodes | One list with a row for each node of the tree: number of the name, what it means, type, expected type, and flags. The value of a constant expression is a row of a list of its own, since few nodes have one | The tree is not changed. One struct instead of one slice for each fact: most questions about a node need several of them. There is a row for each node, so 4 bytes of it are 1 MB for a source of 2 MB, and a new page costs more than what is computed for the nodes in it |
| Declarations | A list in the order of the file: node, type or result, number of parameters, frame cost, its first error, its place in the graph | The head of every function is known before the first body is checked. An error belongs to a declaration (17.1) |
| Expressions | Walked along the links of the tree, without calls. After the types are known, their nodes are read in the order of the list, which is the order of evaluation | They can be as deep as the file has tokens. Blocks are at most 256 deep, so statements use calls |
| Errors | In phases 4 and 5 the first one found in a function is kept, each operand before its operator. In phase 6 the one with the first place | An error found later may only follow from the first one. For phase 6 the place decides (13.3) |
| Unknown types | Two cases. An expression with an error or a doubtful name anywhere in it has failed: it has no type, and so has every expression around it. One whose type is only not known, such as a field with a wrong type, leaves each expression around it the type that does not depend on it: `i64(s.f)` is an `i64`, `u[s.f]` has the type of the elements, `not s.f` is a `bool`, a call has the type of its result. A number, `true` or a literal of an array that does not fit what is asked for counts as the second case. In a length (5.3) the fields of a literal are not compared with their types: the length is the error then. A shift by an amount of unknown type has no type | 17.2 says that an error and a doubtful name go through everything around them. The second case is 13.3, and the official compiler shows where it ends. In v0.6.0 the first case was not settled, and each form had a rule of its own here |
| Two rows for a type | An `Option` or a `Result` written as the type of a field, a payload or a constant, or in it, gets a row of its own if its size is unknown because of a struct or a union in it. In this row it is unknown whether a value needs `copy`, so `copy(x)` has no type and a move has no E6001. All else is compared part by part, so both rows are the same type. A length that is unknown where the type is written does not count | The specification does not say it. The official compiler does it so, but not for the same type in a function. `types.written_outside` |
| Initialization | For each variable without a first value two bits: has a value on every path here, on some path. A variable gets its first value whole (8.2), so its parts need none. The sets are in one slice, with a place for each open block | Loops and branches only need copies, `and` and `or` of whole words |
| Sizes of the tables | A table that is filled at its start is as large as the program needs, not as the largest program of its length could need: the sets of initialization follow from the function with the most variables, a table of pairs has at most 16,384 chains | Filling them was a fifth of the time and most of the memory |
| Arms | A `match` is a statement with branches like `if`: each arm begins with the sets before it, and those that reach its end are joined. There is no way past all arms, because each case has one | The same sets serve |
| `Result[E]` | A row of the form of `Result` whose value has no type. `Ok` alone is a name without a declaration, as `None` is. A `?` that leaves no value has no type, as a call without a result has none | Payloads, layout, `match` and the C ask for the type of a value already, and "none" was an answer before: a case of a union can be without a payload |
| `is` | An `if` whose second child is a pattern, not a block. The pattern is the node of the payload, as in a `match` | Its flow is that of an `if` without `else`, its name that of an arm |
| `drop` | A node with the call, or the `?` after it, as its child. It is checked as the initializer of a `let` without a type, and has no temporary of its own | 37.2 |
| No row | The number -1, `parser.nothing`, not an `Option`: for a row that is stored. A function that searches and whose caller asks at once gives an `Option` | An `Option[i32]` takes 8 bytes, not 4. And most reads of `child` and `parent` know from the kind of the node that it is there. Those of `next` ask more often, but mostly in a loop, for which `is` has no form. Counted and measured in [the log](../log/8b-version-0.6.0.md) |
| `?` | It reads its operand and is a way out. It changes no set: nothing in an expression gives a variable its first value | Only the C knows that it leaves |
| `defer` | Its call is checked, and its names are read, where it stands. In the C it stands at the end of its block | 7.12, 8.6 |
| Views, pools and handles | A slice, a list, a pool and a handle are each a form of their own in the table of types, found by the form and the element. `Arena` is a fixed row like `str`. Each row has its kind: value, view, or managed. Slices, lists, pools and handles have their size at once (5.11, 5.17), whatever the element is | One question, "is it a value type", is asked at 20 places. The element of a handle or a pool can come later in the file, or be the struct with the handle in it |
| Where a type may stand | Each place in the source has one of the positions of 5.10, and one function says which kinds of types a position allows | The table of 5.10 is then one function, not a test at each place |
| Managed structs | A struct is one if a field is written with `Pool`, `List` or `[]` (38.1). A field that repeats a name (E3002) does not count, by 5.2. This is known before any type is worked out | `Pool[World]` with `World` a managed struct is E4020, not a cycle, also when `World` comes later or has the error |
| Order with handles | What stands in the brackets of a `Handle` or a `Pool` in a struct, or is the element of a slice or a `List` there, is not needed by the struct, but the constants in its lengths are. From a constant every name in its type counts. The types in a type are gone over with `program.next_type`: their rows have no useful order | 5.4 and 6.10. The official compiler does the same, also for slices and lists, of which 5.4 does not speak |
| Types in the C | Each type is written after those in it: by its depth (5.6), not in the order in which the types were finished | A field with a handle in it is checked again when all structs are finished, and can get a type then that is younger than its struct |
| No table of who holds what | A view, an arena, a list and a pool never move: 5.10 keeps them out of payloads and results, a field gets its own only where its struct is made (38.2), 7.3 makes them never assigned, 9.6 makes them never copied. So a name is the only thing that holds one, and it is not visible outside of the block of its arena | The rules together leave no way out, so nothing has to follow lifetimes. Each of them is a check at one place, and each has tests on both sides |
| Rows of a pool | `b.rows` is a step of a place with a mark of its own instead of the number of a field. It has no type; what stands around it decides: an index, `.len`, or the whole argument for a slice | 20.1. Borrows (8.7) then see it like a field |
| Arguments for slices | An argument for `ref []T` keeps its own type: an array, a list, a slice or rows. Only the C makes the slice of it | 6.20. The cost of the argument is then 16 in every case, and a place is still a place |
| Parameters of the built-in functions | `library.chi` says how many arguments each one has, and which of them change the first one. The checks, the costs and the C ask there. What is expected of the other arguments follows from the type of the first, so it is set when that one is done | `append(mut l, v)` is then checked like a call of a function of the program, also in the order of its errors |
| Rows held by a loop | The tree of steps of the borrows has a second top that stays for the whole function. Each `b.rows.len` in the end of a range adds the path of `b` there, and takes it away after the loop. Each `mut` argument is looked up in it, but only while something is held | 8.8. One range can name 100,000 pools, so a chain of loops with a comparison for each would take hours |
| Order of errors in a type | A slice or a list in a wrong place is reported before what is wrong in it, but not if it is the whole result or a whole parameter without a mode. A pool is reported after what is in it, and the length of an array comes last | 13.3 allows any error of the declaration. This is the order of the official compiler, so places can be compared |
| Order of errors in a struct or union | First the names of all fields or cases, then that it contains itself, then their types | 13.3 lets each of them be the one that is reported. This is the order of the official compiler |
| Values of constants | A constant with any error in its declaration, also one of its name, has no known value | 13.3. The errors of a value that is not known are not reported |
| Constants in a circle | If there is an E7003, all fields and payloads get their types before the constants are checked | No order is right for a circle. Else a literal would be checked against a field without a type, and an error would be lost |
| Arenas that are shared | In the literal of a managed struct, the arenas of all `alloc_` calls that are the whole value of a field may be the same one. A row of the tree of borrows counts those apart from the others | 20.2 and 38.2 allow it, and only there |
| Arenas | The end of an arena is like a `defer` registered first in its block: the same variable `way` and the same `switch` go on from there | 7.9: it closes after the registered calls and on every way out. Nothing new is needed for `?`, `return`, `break` and `continue` |
| `@noalloc` | The calls of all functions are a graph, made once before phase 6 (`bodies.chi`) and used for the inlining too. From each function with a source (29.2) in it, a list goes back along the calls to all that reach it; it does not go on from a function with the mark. So each marked function has at most one place to look for, in its own body, and it is compared with the other error of phase 6 in this function | 29.2 asks for the smallest set, and this finds it with circles and in linear time. The nodes of a body are not in the order of the text for these tokens, so the first place is the smallest token, not the first node |
| What the passes after the checks need of each function | `bodies.chi` walks the nodes of each function once, and asks `costs`, `inlining`, `memory` and `flow` about each node: the cost of the frame, the calls, whether the function takes memory itself, and its variables that start without a value. The tokens of a function are counted only when C is written | Four walks were four times the nodes from memory. What each question means stays in its own module |
| Not taken in | Asked for each node when its row of the facts is made (`subset.look_at`), before any name is checked, with a number for each feature. Their names and steps are in [`test/features.txt`](../test/features.txt) | `unsupported` comes before all errors of the later phases |

**The C.** One C function for each function, without blocks inside: `if`, loops, `and` and
`or` are jumps to labels. So deep source gives no deep C, which may have 256 brackets
only. Every local and every value of an operation is a C variable whose name has the row of its
node, such as `v12` and `t15`, declared at the start of the function. Literals and names that cannot change
stand for themselves. Operations that can stop are small functions of the runtime, one for
each type, with the line and the column as their last arguments.

Each array and struct type is a C struct with the layout of 5.5, in the order in which they are
complete, so types 1,000 deep give flat C. A place is written as one C expression, after the
checks of its indices; what stands before its last step is never copied. An index into an array
without elements stops first, so its place is written as one in a small object that is never
used. An array or a struct that is the first value of a variable is built in it, without a
copy. Floats are written in base 16, which is exact and short.

A union is a struct with the tag and a C union of the payloads. A `match` keeps the address of its value,
so a long place is written once, and jumps to its arms with a `switch`. Each arm copies its payload
first. `e?` checks the tag, and its value is a temporary like that of a call.

**Ways out.** The calls of the `defer`s of a block stand once, at the end of its block, each with a label
and a jump to the one before it, so they run from the last to the first. A way out of the block (its end, `break`, `continue`, `return` or `?`) puts a number for its kind
in the variable `way` and jumps to the call that was registered last at this place. After the calls, a `switch` on `way`
goes on: to the last registered call of the next block outside, or to the target. Which call that is
follows from the place in the source. So writing the blocks needs only two rows on the way down: the last `defer`
of the function so far, and the last one in the innermost loop. `return` and `?` put the value of the
function in the variable `result` before, which no deferred call can change.

The end of an arena is one more such call: it closes the arena, and stands before the first `defer` of its block, so it runs last. It has a label and
a `switch` like the others.

14.15 lets the arms that leave to the same point share a label. That is not taken over: each way out has its own
jump. Up to a `match` of 2,500 arms in which most leave, clang needs as much time for this C as the whole
`chidoli build`, and for 5,000 arms 14 s in place of 9 ([log](../log/7-unions-and-match.md#speed-and-memory)).

**Payloads.** A payload that is a struct, a union, an `Option` or a `Result` is an array of one element in the C.
14.3 leaves out structs with only simple fields; one rule for all is shorter.

**Arenas and what is in them.** All arenas are in one region of 1 GiB and 24 MiB (14.13), which is reserved when the first one opens.
A local with the name of an arena holds the address, the capacity and what is used. Opening keeps `chd_open` and `chd_top` in the same struct, and closing
puts them back. A slice is a pointer and a length, a list has the capacity too. A pool is as 20.4 says; its functions are
written once in the runtime for elements of any size and work on the slots only. The generated C moves the element itself, by plain assignment,
so that no rule about the types behind a pointer (C11 6.5) is broken and clang sees the size. Two pointers are never compared.

A slice of an array has the address of its first element. An array without elements has no such address in the C, so its slice has
a null pointer and the length 0, and every index into it stops first.

If the system takes back the memory of the region, the program ends with 104 (11.7). The handler of the signal looks whether the
address is in the region; all other addresses are the end of the stack. The two bounds of the region are atomic objects,
because a handler may read no others (14.7).

An allocation gives back its elements together with their number, and the code after it takes the number from there. A C compiler that
sees a constant number which always stops would warn about the loop after it. This also hides the capacity of a
list, so clang does not fold hundreds of checks into one very large block.

**Output.** `print` writes a line with one call (12.4), a string and its line feed with one `writev`. After a short write or
`EINTR` it goes on with the rest. `test/writes.sh` counts the calls.

A constant is a static object. If it consists only of literals, its C has them as data. All
others are filled by one C function, `chd_constants`, before `main` runs. It writes each part once,
with a pointer to the array or struct around it, so constants inside each other give flat C too.

A long array literal is written through a pointer that is hidden from the C compiler
(`long_literal` in `emit.chi`). Clang needs time with the square of the number of values that it sees
going into one variable. The same happens with tens of thousands of single assignments to one array
in one function; those are left as they are.

**Functions that become parts of others (11.8).** The frame of a function may be at most four times its cost. If clang puts
a function with a large frame into a small one that calls itself, the stack ends before the budget does. So the rule of 11.8
says which functions may be put into others, and asks for another build if a frame is too large. That needs the reports of the C
compiler, which `out/compile` never sees. The work is split:

- `out/compile` decides which functions to inline ([`src/inlining.chi`](../src/inlining.chi)), and writes the C **once**. Each head
  begins with `CHD_INSIDE` or `CHD_FUNCTION`, whose meaning depends on the macro `CHD_ATTEMPT`, and has the cost in a comment.
- [`cc.sh`](../cc.sh) starts the C compiler, with the attempts of 11.8 one after the other, reads the frames with
  [`frames.awk`](../frames.awk), and takes the first attempt in which every function passes. Each function that is not put into others needs a
  report, or the build fails: a C compiler that says nothing about its frames has shown nothing. What the C of an export
  needs for itself may have 16 KiB together, the start too, and with the constants 48 KiB (35.10). All functions of the
  runtime together may have 16 KiB, which is stricter than the 32 KiB with the C library that 35.10 allows.
- Without `CHD_ATTEMPT` every function is `noinline`. So who builds the C alone, without a check, gets the slow and safe form.

The host program could start the C compiler too. But then it would need the flags, a place for files and a way to find the
compiler, and all tests that build the C differently would need another way in.

The choice begins in the order of the names in C, as 11.8 says. These are the names of 23.15, such as `chdu_m__f`. The C here has the
number of the file in place of `m`, so the names are compared and not the C. Which function is chosen changes nothing that a program
does.

An address, a slice, a string or a number that is a parameter is copied into a `const` local at the start of its function, as 14.7
says. Else clang reads it from the struct again in each round of a loop, because it cannot know that nobody changes it.

**Runtime.** It is text, one string literal for each line, so the compiler needs no file but its input. What programs
and libraries share is in [`src/runtime.chi`](../src/runtime.chi). Only a program has what is in
[`src/process.chi`](../src/process.chi): the thread with its stack, the region of the arenas, the handler of signals and
`main`. Only a library has what is in [`src/calls.chi`](../src/calls.chi). Both give the same few functions to the
rest: where an arena opens (`chd_arena_open`), and how everything ends after a stop (`chd_end`).

**Libraries.** For each export there are two C functions (35.10). The outer one has the name in C. It checks the
arguments in the order of 35.7, and has one small function for each kind of check. It puts the arguments into a struct. The
inner one, `chd_body_<n>`, calls the function of the program. It runs under `setjmp`. `chd_end` of a library is a `longjmp` to
it, past all frames of Chidoli. No frame there holds anything that needs an end: the arenas are parts of the work block, and the
next call begins with an empty one. This is why a stop needs no work.

- A world stands at the start of the block of C. Before its fields there is a head of 32 bytes: a mark, the
  type as an address in this library, the address of the block and its length. Closing clears it. So a world that was moved,
  closed, overwritten by another one or that belongs to another library is recognized by a comparison (35.7).
- A function that opens a world does not return it. It gets the address of the block and writes the struct there itself,
  as its last act, so no large struct is copied twice.
- The header is written by [`src/header.chi`](../src/header.chi) from the same tables of types. The same functions write the
  structs and the parameters into the C of the library, so the exports have the types that their callers see (27.5), and
  C asks for that (C11 6.5.2.2). The structs stand before the other headers of C: one of them can have a macro with the name
  of a field. Inside of the library each type has a second struct with the same layout and its own names, and an address
  changes its type where the call is made.

Not taken over is the form of 35.10 for few parameters, which come in registers. It only makes calls faster.

**Memory.** As in the [formatter](design.md#data), every capacity follows from the length of
the source. The text of the C has at most 360 bytes for each node, and the names.

### Generic declarations

**One check, then copies.** The declaration of a generic function or type stands in the tree once and is checked once
(24.3), like any other. Each of its type parameters is a type with a row of its own. After phase 6, each **use** (24.6) of a
function gets a copy of its nodes and of the facts about them, in which the types of this use stand in the place of the type
parameters, and a row in the list of the declarations. All that comes after the checks (costs, the choice of 11.8, the C)
then sees functions without type parameters only, and is the same code as before. The declaration that was copied is a
*generic row*, and these passes leave it out. 24.6 limits all uses to 1,000,000 tokens, so the copies are limited too.

| What | Choice | Reason |
| --- | --- | --- |
| Lists of type arguments | A tree in the table `types`, where each row has the form `form_given`: it stands for a declaration with its first arguments, and knows the row before it and the last argument. It is found by the row before it and this argument in the table of pairs that finds arrays too. A whole list is a row, and that row is the use | Two uses are the same if their numbers are, whatever the number of arguments. A row can tell the type or the function that was made for it. In `types`, a walk through a type goes through its arguments with the same code |
| Generic types | The row of the declaration is its type with its own parameters as the arguments. Each other list of arguments has a row in `types` with its own fields, which are made by putting in the arguments when something looks into the type for the first time | Most types are only passed on. `Handle[Chain[T]]` needs no field of `Chain` |
| Size | A type that is made before its fields are known has the mark `waits`. Its size is found when it is asked for, from the parts on, without calls. While the declaration itself waits, a use of it stays with the mark, and so does all that contains it. Each new round of the checks (17.2) sets all marks again. A type with a type parameter in it has no size, and is never asked | The declaration of a type in a handle may not be finished when the type is named. A chain of types can be as long as the file. Nothing in the language gives the order of the declarations a meaning, and a size that is asked for too early is wrong without a word |
| What is known without the fields | For each type parameter whether its declaration contains it (24.2), and for each declaration whether it needs `copy` whatever its arguments are. So the need for `copy` of `Pair[i32, T]` follows from the arguments | The fields can take 2^39 types (the example with `S0` in 24.6) |
| Putting in | `generics.put_in` walks a type with a list as its stack, and keeps what it found in the row of the type, with the number of this walk | A type can be as deep as the file, and a type that stands in it at two places would be walked twice at each level |
| Type arguments of a call (24.4) | Each open call has its type parameters on one stack in the facts, `none` for one that is not settled, unknown after an error. An expression leaves before the one around it goes on, so the top of the stack is always that of the call that is asked about | The calls inside each other, up to 256 by 12.6, need one stack and no list of their own |
| Order of the arguments | Two flags for each expression, open and with `None` or `[]` in it, are found with the nodes. An argument is followed by the next one of the same group, then by the first one of the next group | 24.4, point 2. Each argument is looked at three times at most |
| Predeclared structs | `Vec2`, `Vec3` and `Vec4` have the first rows after the primitive types, with fields | Then a vector is a struct everywhere but in the operators and the swizzles |

**Errors.** What is written in a generic declaration is checked in phases 4 to 6 as in others. A type in which a type parameter
stands has no size there, so 5.6 and the frame cost wait for the uses. Phase 7 comes only after all others, in this order:

1. E4033 for a circle with a function (24.7). The arrows are found from the names as they are written for types, and from the
   lists that the calls have settled for functions. A circle of types alone is found with the circles of 5.4, before any type is made.
2. All places that name a generic declaration, in the order of the text. A place outside of generic declarations is an origin:
   the use that it names and all that this one leads to are gone through with a list, and belong to this origin if no place
   before had them. The tokens are counted on the way.
3. At the first origin with an error: E9001, then E4012, then E4039, then E4019.
4. Types without a type parameter in generic declarations without uses have the same limit, counted apart.

**Limits.** The tables have room for what 24.6 allows: 1,000,000 tokens of uses, as many for the types of declarations without
uses, and as many for what the bodies look into. Sizes are found for types of the first two kinds, each type once, so a right program needs
2,000,000 tokens for them at most. After more of them one of the two limits is exceeded: no size is found any more, and
24.6 lets the E4012 go then, because E9001 follows. A case without a payload is one token, so the fields can be as many as
the tokens. Constants have no limit before phase 7. A case in one finds the type of its payload alone, and a struct literal has
at least three tokens for each field. The room is asked for and not touched, so a small program does not pay for it. For the
longest text it is 1,006 of the 1,024 MiB that C can give a library (35.6), so there is none for what only a wrong program would need.
No limit counts what constants look into before phase 7, so 50,000 constants, each with 65 types, can ask for more. Therefore the types that are made from
others are counted apart from those of the text, which have a room of their own: at most one for each token. When there is no room, what was asked for
is unknown from then on, and phase 7 gives E9001 where it needs such a type, or before that, where the limit is. The most that one token or node can add to each table stands
at `room_for` in `generics.chi`, and `dense` in `test/limits_generics.sh` makes a program of almost only this form for each of them. Bodies find no
new types after that, so some of the errors in them are not reported, but the program is refused.

**Long types.** The type of a parameter can be as long as half of the file, and the other half can call the function. What came of a walk
over a type of 256 bytes or more is kept for the same type and the same settled type arguments (`answers.chi`). Other types are walked through each time.

`test/limits_generics.sh` makes a program on both sides of each limit. The longest of them take 0.2 s and 91 MB. The C can be
much larger than the source: 16,383 types, each of which has a name of two letters and two cases, are 8 MB. The names of copies count for its
capacity, and a string in a generic function stands once in the C, for all copies: with one in each, 1 MB of source
could become some GB.

**C.** A use has the name `chdg_<n>_<name>` with the number of its declaration row or its type row (24.9). A use is one function for 11.8 and for
the budget of the stack. Two copies of one call are one call in the program for 11.8, so each copy knows how far its nodes
are from the first ones.

**Modules.** A generic declaration belongs to its module as any other, and its uses too, whoever names them. So the text
of the function is checked with what is visible there, and the types of a use are not asked whether they are visible (23.6).

### Vectors

`Vec2`, `Vec3` and `Vec4` are structs for all passes: the first three after the primitive types, with the fields `x`, `y`, `z`, `w`. So their
literals, their fields as places, `copy`, parameters and sizes needed no code. Three things did:

- **Operators.** The type of `v * f` is found by `expressions.math_type`. A literal beside a vector is an `f32` for `*` and `/`, whatever stands first.
  In C, `data.write_vector_operation` computes one field after the other from operands that were evaluated before. The C has no vectors of the
  processor: the C compiler makes them where it can, and the bits are the same, since each field has one operation that is rounded
  once (`-ffp-contract=off`).
- **Swizzles.** `v.zyx` is a member whose `symbol` says that it is none of a struct. Only its letters in the source are kept.
  It is a value, never a place.
- **Order.** `dot` is `x*x + y*y + z*z` from the left and `cross` as 22 writes it, so that the bits are those of the official compiler.

## What is recorded

As in the [first goal](design.md#what-is-recorded), one file for each step in
[`log/`](../log/README.md). These questions are new:

- What does Chidoli lack for tables of names and types? The first goal needed neither.
- Which errors in our own code did the rules of the language find?
- How long does the generated C take to build, and how fast is it, against that of the
  official compiler?
- How much time and memory does checking take for each line?
