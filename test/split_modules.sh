#!/bin/sh
# split_modules.sh <folder> <start of the names>: makes a folder with a program of several modules for each program
# of standard input. In this form, `=== <name>` begins a program and its main module, and `--- <file>` another file
# of it. What stands before the first program is a comment.
set -u
cd "$(dirname "$0")/.." || exit 1
awk -v folder="$1" -v first="$2" "$(cat test/fresh.awk)"'
    /^=== / {
        if (file != "") close(file)
        program = folder "/" first $2
        file = program "/main.chi"
        system("mkdir -p \"" program "\"")
        fresh(file, folder)
        printf "" > file
        next
    }
    /^--- / { close(file); file = program "/" $2; fresh(file, folder); printf "" > file; next }
    file != "" { print > file }'
