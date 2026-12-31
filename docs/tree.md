# Output of the parser

`parse <file>` writes the tree of a file to standard output, one line for each
node: a node before its children, the children in the order of the source. Like
the output of the lexer, it is a form for tests, not a part of the formatter.

```text
<depth> <start> <end> <kind> <text>
```

- `<depth>` is 0 for a top-level declaration, and one more for each level below.
- `<start>` is the offset of the first byte of the node's first token, `<end>`
  the offset just after its last token. An inserted terminator, a comment and a
  final `,` of a list belong to no node by themselves. A declaration begins at
  its `@noalloc` or `pub`, if it has one.
- `<text>` is given below. Its parts are separated by one space. A node without
  a text has no space after the kind.

A name with a module name before it (`qual`, 3.23) is written as one part, with
a `.` and without what may stand between the tokens: `score.total`.

The depth is not limited by the 256 brackets of 12.6: `1 + 1 + 1 …` and
`else if` go deeper, up to the number of tokens. Such files must work too.

## Declarations

| Kind | Text | Children |
| --- | --- | --- |
| `import` | name | |
| `start` | string | |
| `fn` | name, marks | type parameters, parameters, result type, block |
| `export` | string, name, marks | parameters, result type, block |
| `extern` | string, name, marks | parameters, result type |
| `struct` | name, marks | type parameters, fields |
| `union` | name, marks | type parameters, cases |
| `distinct` | name, marks | type |
| `resource` | name, marks | |
| `const` | name, marks | type, expression (a global `let`) |
| `type_param` | name | |
| `param` | name, and `ref`, `mut` or `move` | type |
| `field` | name | type |
| `case` | name | type of the payload |

The marks are `noalloc` and `pub`, in this order, each only if it is there.
A string is written as in the source, with its quotes. What the source leaves
out has no node.

## Types

| Kind | Text | Children |
| --- | --- | --- |
| `type` | name | types in the brackets (also of `List`, `Map` and the others of 3.15) |
| `array_type` | | expression, element type |
| `slice_type` | | element type |
| `soa_type` | | an `array_type` or a `slice_type` |

## Statements

| Kind | Text | Children |
| --- | --- | --- |
| `block` | | statements |
| `let`, `var` | name | type, source |
| `assign` | operator | target, value |
| `if` | | condition, block, then the `if` or `block` after `else`; with `is` (37.5): source, pattern, block |
| `for` | name, if it has a range | the start and end of the range, or the condition, or nothing; block |
| `arena` | name | capacity, block |
| `match` | | source, arms |
| `arm` | | pattern, block |
| `pattern` | the names before the parentheses as one part with `.`; then the name in them | |
| `defer` | | call |
| `drop` | | the call, or the `try` around it |
| `break`, `continue` | | |
| `return` | | source |

A call as a statement is its `call` node, with nothing around it, and `f(x)?` as
one its `try` node.

A source (the grammar's `source`) or an argument is the expression, or a node
`move` or `mut` with the expression as its child.

## Expressions

| Kind | Text | Children |
| --- | --- | --- |
| `binary` | operator, `and` and `or` included | left, right |
| `unary` | `-`, `~` or `not` | operand |
| `paren` | | the expression in the parentheses |
| `field` | name after the `.` | operand |
| `index` | | operand, index |
| `try` | | operand (the `?`) |
| `call` | name | arguments |
| `value` | the names with `.` (`Shape.Circle`); then `()` if it has parentheses | expressions in them |
| `struct_lit` | name | `init` nodes |
| `init` | name | expression |
| `array` | | elements |
| `name` | name | |
| `int`, `float`, `string`, `byte`, `bool` | as in the source | |

`field` is the kind of two different nodes: below a `struct` that of a
declaration, elsewhere that of an expression.

## Example

`fn half(n: i64) -> i64 {`, `    return n / 2`, `}`:

```text
0 0 43 fn half
1 8 14 param n
2 11 14 type i64
1 19 22 type i64
1 23 43 block
2 29 41 return
3 36 41 binary /
4 36 37 name n
4 40 41 int 2
```

## Errors

If the file has an error of phases 1 to 3 (13.3), nothing but one line is
written, as by `lex`, and the exit code is 1:

```text
error <code> <line> <column>
```

Imported files are not read. Exit code 2 is for a file that cannot be read and
for wrong arguments.

## Parentheses

`parse --parens <file>` writes the source itself, byte for byte, but with a `(`
directly before and a `)` directly after each `binary` and each `unary` node.
Errors are as above.

This is how the tree is compared with the official compiler, which does not show
its own: it must accept the new file as it does the old one, and generate the
same C for both, except for the columns in it.
