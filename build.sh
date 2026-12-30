#!/bin/sh
# Builds out/lex, out/parse and out/format from src/. Agents run it only in a sandbox.
set -eu
cd "$(dirname "$0")"
chidoli=${CHIDOLI:-.tools/chidoli}
mkdir -p out
for name in lex parse format; do
    "$chidoli" check --c-header "src/${name}_main.chi" > "out/$name.h"
    "$chidoli" build --library "src/${name}_main.chi" -o "out/${name}_main.o"
    ${CC:-clang} -std=c11 -O2 -Wall -Wextra -Werror -I out "src/$name.c" "out/${name}_main.o" -o "out/$name"
done
