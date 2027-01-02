# selfhost

**This is an experiment.** It is not the Chidoli compiler: the official
compiler is written in Go, in
[chidoli-lang/chidoli](https://github.com/chidoli-lang/chidoli).

Here AI agents write parts of a Chidoli compiler in Chidoli. No code is written
by hand. The questions are:

- Can AI agents write a larger program in Chidoli, correctly and without
  detours?
- What is hard to write, hard to read, slow or missing in the language?

Whatever is hard is written down here as a point to improve, not hidden.

## Status

The [lexer](src/lexer.chi), the [parser](src/parser.chi) and the
[layout](src/layout.chi) work. For all of the 5,022 test files of the official
compiler, `out/format` gives the same bytes or the same error as `chidoli fmt`. The
experiment was then [judged](log/4-judgement.md): AI agents can write a program of this
size in Chidoli, and two detours are proposed as changes of the language.

The second goal is a [compiler](docs/compiler.md) for the part of the language that `src/` itself uses. It **compiles its
own source**: `test/self.sh` builds the lexer, the parser, the formatter and the compiler with it, and they write the same bytes
as those that the official compiler builds. It compiles programs and libraries of several modules. What it does not know it reports
as `unsupported`. Step 10 [judges](log/10-judgement.md) this goal. The compiler in Go stays the official one.

The third goal is the [whole language](docs/whole-language.md). Its first step, 11, is done: [v0.6.1](log/11-version-0.6.1.md), with
lists and slices as fields of a struct. This version is not accepted yet. So is the first half of step 12: [generic functions and
types, and vectors](log/12a-generics-and-math.md). A [step for speed](log/12-speed.md) followed. Maps and columns are next.

The first goal is the formatter: a lexer, a parser and the layout of
`chidoli fmt`, whose output must equal that of the official compiler byte for
byte.

Its plan is in [docs/design.md](docs/design.md), the records are in
[log/](log/README.md).

## Building

`./build.sh` makes `out/format`, the formatter ([docs/format.md](docs/format.md)),
`out/lex` and `out/parse`, which show its first two steps
([docs/tokens.md](docs/tokens.md), [docs/tree.md](docs/tree.md)), and `out/compile`, the compiler,
which writes C ([docs/compiler.md](docs/compiler.md#what-the-program-does)). These scripts
compare them with the official compiler:

| Script | Compares |
| --- | --- |
| `test/lex.sh`, `test/lex_edge.sh` | Lexical errors: in the test files, and in random lines and at the limits |
| `test/parse.sh`, `test/parse_edge.sh`, `test/parse_forms.sh` | All errors up to the syntax: the same, and in a grid of the forms of section 37 |
| `test/parens.sh`, `test/parens_edge.sh` | The tree, by the C that a file gives with all its parentheses: in the test files, and in random mixtures of operators |
| `test/format.sh`, `test/format_edge.sh` | The layout, byte for byte: of the test files, and of files with a random layout, at the limits, very long or very deep |
| `test/compile.sh`, `test/compile_edge.sh` | The errors of a program, or what it does when its C is built: for the test files, by their headers, and for own programs, at the limits, very long or very deep |
| `test/changed.sh` | The same for test files in which one word was changed |
| `test/changed.sh -m` | The same for test files that were split into modules, and for broken modules |
| `test/library.sh` | Libraries: the header, and what a C program sees that calls each exported function with right and wrong arguments |
| `test/exports.sh` | Libraries: the errors and the header, and that the C can be built, for the test files and grids |
| `test/self.sh` | Not with the official compiler: the three stages of the compiler that compiles itself. `--run` gives another script the programs of stage 2 |
| `test/attempts.sh` | Not with the official compiler: which functions 11.8 puts into others, that `cc.sh` takes the right attempt, and that it takes none without a check |
| `test/usage.sh` | That what is no source file, such as a pipe, is refused and ends the compiler |
| `test/compile_stack.sh` | Not with the official compiler: the real frame of each function in the C with its cost, so that a program never ends by a crash |
| `test/writes.sh` | Not with the official compiler: how many writes `print` needs, and that short ones lose nothing |

They need, from commit `ef745685` (v0.6.1, not accepted yet) of
[chidoli-lang/chidoli](https://github.com/chidoli-lang/chidoli):

- `.tools/chidoli`: the compiler
- `.tools/tests/`: a copy of `tests/v0.6.1/`

`out/compile` only writes C. `./cc.sh file.c -o program` builds it with the functions inlined that 11.8 chooses, and checks the
frames.

## License

[MIT](LICENSE)
