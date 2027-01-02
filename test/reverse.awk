# Writes the declarations of a program in the opposite order, each with the comments before it. The language gives the
# order no meaning (4.3), but a compiler finds things in some order. The official tests and most programs that people write
# have a declaration before its uses.
#
# A declaration begins at the start of a line, and lines that go on with it begin with a blank or a closing bracket.
/^import/ { print; next }
/^[^]) \t}]/ && !comment { parts++ }
{ part[parts] = part[parts] $0 "\n"; comment = /^\/\// }
END { for (i = parts; i >= 0; i--) printf "%s", part[i] }
