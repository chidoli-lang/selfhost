# Output of the lexer

`lex <file>` writes what the lexer finds to standard output, one line for each
item, in the order of the file; an inserted terminator comes before a comment
that starts at the same place. It is a form for tests, not a part of the
formatter.

```text
<start> <length> <kind>
```

`<start>` is the offset of the first byte, from 0, and `<length>` the number of
bytes. The rules are sections 2, 12.6, 29.1 and 31 of the specification.

| Kind | Item |
| --- | --- |
| `name` | An identifier, predeclared names (2.6) included |
| `word` | A keyword (2.4), `true` and `false` included |
| `int`, `float` | A number |
| `string`, `byte` | A literal, with its quotes |
| `mark` | `@noalloc` |
| `op` | An operator or a punctuation (2.9) |
| `line` | An inserted terminator `NL` (2.12): its start is the end of the token before it, its length 0 |
| `comment` | A comment, from its `//` to the end of the line, without the LF or CRLF |

The exit code is 0.

If the file has an error of phase 1 or 2 (13.3), nothing but one line is
written, and the exit code is 1:

```text
error <code> <line> <column>
```

Which error that is follows from 13.3: first the size of the file, then the
other limits that 12.6 checks lexically (number of
tokens, identifier length, open brackets), then the first lexical error.
Line and column are those of 13.1. A file that cannot be read, or another number
of arguments, gives exit code 2 and a message on standard error.
