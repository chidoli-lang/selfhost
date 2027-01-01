# Reads the header of a test (15.2). Writes to `want` what out/compile must write for a
# test that expects errors, or the exit code and the place for one that runs, and to
# `text` the standard output that is expected. Prints error, stop or run.
# A file with the line ends of 2.1.
{ sub(/\r$/, "") }
/^\/\/ expect: compile-error / && NF == 8 {
    kind = "error"
    print "error", $4, $6, $8 > want
}
# In another file than the main module.
/^\/\/ expect: compile-error / && NF == 9 {
    kind = "error"
    print "error", $4, $7, $9, $5 > want
}
/^\/\/ more-errors: / { print "more", $3 > want }
/^\/\/ expect: stop / {
    kind = "stop"
    if (NF == 9) print "stop", $4, $7, $9, $5 > want
    else print "stop", $4, $6, $8 > want
}
/^\/\/ expect: run$/ { kind = "run" }
/^\/\/ stdout:$/ { inside = 1; next }
/^\/\/ end$/ { inside = 0 }
inside { print substr($0, 4) > text }
!/^\/\// { exit }
END { print (kind == "" ? "none" : kind) }
