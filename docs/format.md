# The formatter

`format <file>` writes the canonical layout (section 16) of a file to standard
output. The file itself is not changed. The exit code is 0, whether the file
had this layout or not.

The output equals, byte for byte, what `chidoli fmt` leaves in the file.

If the file has an error of phases 1 to 3 (13.3), or the output would break a
limit that the file meets (16.3: E9001 at line 1, column 1), nothing but one
line is written, as by `lex` and `parse`, and the exit code is 1:

```text
error <code> <line> <column>
```

Exit code 2 is for a file that cannot be read and for wrong arguments.
