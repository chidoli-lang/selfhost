#!/bin/sh
# Builds out/lex from src/. Agents run it only in a sandbox.
set -eu
cd "$(dirname "$0")"
chidoli=${CHIDOLI:-.tools/chidoli}
mkdir -p out
"$chidoli" check --c-header src/lex_main.chi > out/lex.h
"$chidoli" build --library src/lex_main.chi -o out/lex_main.o
${CC:-clang} -std=c11 -O2 -Wall -Wextra -Werror -I out src/lex.c out/lex_main.o -o out/lex
