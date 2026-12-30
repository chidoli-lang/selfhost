# Step 0: probe

2026-12-30, compiler v0.4.0 (`99c7feba`), Claude Opus 5.6. The program is
[`docs/probe/probe.chi`](../docs/probe/probe.chi).

## Counts

- 163 lines of Chidoli. The author had just read the quick reference and parts
  of the specification.
- Accepted at the second run of the compiler. The layout was canonical at the
  first.
- Errors: E5009 once.

## Detours

- The map of names is a parameter of its own beside the state of the parser, in
  each function that parses. Direct form: a field of the state.
- Names are found through a hash and a chain written by hand. Direct form: a map
  with a string as its key.

## Errors for code that was right

- E5009 for `intern(source, start, p.at - start, mut heads, mut p)`: the number
  `p.at - start` is computed before the call, so nothing would have gone wrong.
  It needs a `let` first. The message said exactly that.

## Bugs

None found, with three inputs.

## Speed and memory

Not measured.
