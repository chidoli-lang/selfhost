# Log

One file for each step of [the design](../docs/design.md#steps). Two sum up
the others: [the judgement](4-judgement.md) of the first goal and [that](10-judgement.md)
of the second, a [compiler](../docs/compiler.md). The third, the [whole language](../docs/whole-language.md), begins with
[v0.6.1](11-version-0.6.1.md). Its counts come from the scripts in
[10-counts/](10-counts).

Each file names the date, the version of the compiler and the AI model, and has
these parts:

- **Counts:** lines of code, runs of the compiler until each piece was
  accepted, error codes with their number.
- **Detours:** place, reason, and the direct form that the language does not
  allow.
- **Errors for code that was right:** the code, and what had to change.
- **Bugs:** how each was found: compile error, stop, comparison or review.
- **Hard to read:** places where a reader went wrong.
- **Speed and memory:** with the machine and the command.

Runs that failed are recorded like those that worked.
