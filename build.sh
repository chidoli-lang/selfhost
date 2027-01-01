#!/bin/sh
# Builds lex, parse, format and compile from src/. Agents run it only in a sandbox.
#
# They go to out/, or to the folder in OUT: then a test that uses out/ can go on. With names as arguments, only these.
set -eu
cd "$(dirname "$0")"
chidoli=${CHIDOLI:-.tools/chidoli}
out=${OUT:-out}
mkdir -p "$out"
[ $# -gt 0 ] || set -- lex parse format compile
for name; do
    "$chidoli" check --c-header "src/${name}_main.chi" > "$out/$name.h"
    "$chidoli" build --library "src/${name}_main.chi" -o "$out/${name}_main.o"
    ${CC:-clang} -std=c11 -O2 -Wall -Wextra -Werror -I "$out" "src/$name.c" "$out/${name}_main.o" -o "$out/$name" -lm
done
