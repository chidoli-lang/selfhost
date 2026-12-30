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

The [lexer](src/lexer.chi) works: it finds the same errors as the official
compiler in all of its 5,022 test files. The parser is next.

The first goal is the formatter: a lexer, a parser and the layout of
`chidoli fmt`, whose output must equal that of the official compiler byte for
byte. Whether the experiment goes on after that is decided then.

The plan is in [docs/design.md](docs/design.md), the records are in
[log/](log/README.md). Anything recorded here before that is an interim result.

## Building

`./build.sh` makes `out/lex`; [docs/tokens.md](docs/tokens.md) describes its
output. `test/lex.sh` and `test/lex_edge.sh` compare it with the official
compiler. They need, from commit `99c7feba` of
[chidoli-lang/chidoli](https://github.com/chidoli-lang/chidoli):

- `.tools/chidoli`: the compiler
- `.tools/tests/`: a copy of `tests/v0.4.0/`

## License

[MIT](LICENSE)
