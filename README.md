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

The [lexer](src/lexer.chi) and the [parser](src/parser.chi) work: they find the
same errors as the official compiler in all of its 5,022 test files. The layout is
next.

The first goal is the formatter: a lexer, a parser and the layout of
`chidoli fmt`, whose output must equal that of the official compiler byte for
byte. Whether the experiment goes on after that is decided then.

The plan is in [docs/design.md](docs/design.md), the records are in
[log/](log/README.md). Anything recorded here before that is an interim result.

## Building

`./build.sh` makes `out/lex` and `out/parse`; [docs/tokens.md](docs/tokens.md) and
[docs/tree.md](docs/tree.md) describe their output. These scripts compare them with
the official compiler:

| Script | Compares |
| --- | --- |
| `test/lex.sh`, `test/lex_edge.sh` | Lexical errors: in the test files, and in random lines and at the limits |
| `test/parse.sh`, `test/parse_edge.sh` | All errors up to the syntax: the same |
| `test/parens.sh`, `test/parens_edge.sh` | The tree, by the C that a file gives with all its parentheses: in the test files, and in random mixtures of operators |

They need, from commit `99c7feba` of
[chidoli-lang/chidoli](https://github.com/chidoli-lang/chidoli):

- `.tools/chidoli`: the compiler
- `.tools/tests/`: a copy of `tests/v0.4.0/`

## License

[MIT](LICENSE)
