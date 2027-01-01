#!/bin/sh
# Compares the libraries of out/compile with those of the official compiler (35). Run it in the sandbox, after
# build.sh.
#
#   test/library.sh [--cc <cc>] [--sanitize] [<file>...]
#
# Without a file: all programs of test/libraries, and those that test/types_library.sh makes. Beside each `<name>.chi` or
# folder `<name>` is a C program `<name>.c` that calls it. It is built with each of the two libraries and the header of
# each, and what it prints must be the same. So must be the two headers. The object file defines only the exports and
# needs only the names of 35.1. A folder `second` in the folder is another library for the same C program.
#
#   --cc <cc>     another C compiler
#   --sanitize    also with the sanitizers, for the library of out/compile
#
# COMPILE is another compiler to test than out/compile.
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL
cc=${CC:-clang}
sanitize=no
while [ $# -gt 0 ]; do
    case $1 in
    --cc) cc=$2; shift ;;
    --sanitize) sanitize=yes ;;
    *) break ;;
    esac
    shift
done
compile=${COMPILE:-out/compile}
flags=$(test/c_flags.sh "$cc") || exit 1
temp=$(mktemp -d) || exit 1
trap 'rm -rf "${temp:?}"' EXIT
whole=no
if [ $# -eq 0 ]; then
    whole=yes
    mkdir "$temp/made"
    test/types_library.sh "$temp/made" || exit 1
    set -- test/libraries/*.chi test/libraries/*/ "$temp"/made/*.chi
fi

differ=0
count=0
fail() {
    echo "DIFFERS $1"
    differ=$((differ + 1))
}

# run <which> <flags>: builds the C program with the library <which>.o and its header, and runs it.
run() {
    which=$1
    shift
    # shellcheck disable=SC2086
    "$cc" -std=c11 -O1 -pthread -I test/libraries "-DHEADER=\"$temp/$which.h\"" "-DSECOND=\"$temp/$which.second.h\"" \
        "-DSTACK=$stack" "$@" "$caller" "$temp/$which.o" ${second:+"$temp/$which.$second"} -o "$temp/$which" -lm > "$temp/$which.out" 2>&1 || return 1
    (ulimit -t 60 -f 200000; exec "$temp/$which") > "$temp/text" 2>&1
    echo "exit code $?" >> "$temp/text"
    # The text of a stop is free (13.2).
    sed 's/\(stop\[R[0-9]*\] [^ ]*:\) .*/\1/' "$temp/text" > "$temp/$which.out"
}

# library <main file> <end of the names>: builds both versions of it and compares what can be seen without a call.
library() {
    main=$1
    if ! .tools/chidoli build --library "$main" -o "$temp/theirs$2.o" 2> "$temp/message" ||
        ! .tools/chidoli check --c-header "$main" > "$temp/theirs$2.h"; then
        fail "$main: the official compiler: $(head -n 1 "$temp/message")"
        return 1
    fi
    if ! "$compile" --library "$main" > "$temp/ours$2.c" || ! "$compile" --header "$main" > "$temp/ours$2.h"; then
        fail "$main: $(head -n 1 "$temp/ours$2.c")"
        return 1
    fi
    cmp -s "$temp/theirs$2.h" "$temp/ours$2.h" ||
        fail "$main: the header: $(diff "$temp/theirs$2.h" "$temp/ours$2.h" | sed -n 2p)"
    if ! CC=$cc CC_FLAGS=$flags ./cc.sh --library "$temp/ours$2.c" -o "$temp/ours$2.o" 2> "$temp/message" || [ -s "$temp/message" ]; then
        fail "$main: C: $(head -n 1 "$temp/message")"
        return 1
    fi
    # Names with `_` before them on some systems.
    nm "$temp/ours$2.o" | awk -v header="$temp/ours$2.h" '
        BEGIN {
            while ((getline line < header) > 0) if (line ~ /^int32_t /) {
                sub(/^int32_t /, "", line); sub(/\(.*/, "", line); wanted[line] = 1
            }
            n = split("bcmp bzero clock_gettime memchr memcmp memcpy memmove memset memset_pattern16 snprintf sprintf sqrt sqrtf strcpy strlen trunc truncf write writev", list, " ")
            for (i = 1; i <= n; i++) used[list[i]] = 1
        }
        { name = $NF; kind = $(NF - 1); if (apple) sub(/^_/, "", name) }
        kind == "U" && name !~ /^_/ && !(name in used) { print "needs " name }
        kind ~ /^[A-TV-Z]$/ && kind != "N" { if (name in wanted) delete wanted[name]; else print "defines " name }
        END { for (name in wanted) print "does not define " name }
    ' apple="$(uname | grep -c Darwin)" > "$temp/names"
    [ ! -s "$temp/names" ] || fail "$main: the object file $(head -n 1 "$temp/names")"
}

for file; do
    file=${file%/}
    [ -e "$file" ] || continue
    count=$((count + 1))
    before=$differ
    main=$file
    [ ! -d "$file" ] || main=$file/main.chi
    caller=${file%.chi}.c
    library "$main" "" || continue
    second=
    if [ -d "$file/second" ]; then
        library "$file/second/main.chi" .second || continue
        second=second.o
    fi
    # A stack for the thread of start.c with only a little more than the library is told. The C library needs some.
    stack=1114112
    run theirs && run ours || { fail "$file: the C program: $(grep -m 1 error "$temp/$which.out")"; continue; }
    cmp -s "$temp/theirs.out" "$temp/ours.out" ||
        fail "$file: $(diff "$temp/theirs.out" "$temp/ours.out" | sed -n 1,3p | tr '\n' ' ')"
    grep -q "^exit code 0$" "$temp/theirs.out" || fail "$file: the C program does not reach its end"
    lines=$(wc -l < "$temp/theirs.out")
    if [ $sanitize = yes ]; then
        checks="-g -fsanitize=undefined,address,float-cast-overflow -fno-sanitize-recover=all"
        stack=268435456
        # shellcheck disable=SC2086
        "$cc" $flags $checks -c -fPIC "$temp/ours.c" -o "$temp/ours.o" 2> "$temp/message" && run ours $checks ||
            fail "$file: with the sanitizers: $(head -n 1 "$temp/message")"
        cmp -s "$temp/theirs.out" "$temp/ours.out" ||
            fail "$file: with the sanitizers: $(diff "$temp/theirs.out" "$temp/ours.out" | sed -n 1,3p | tr '\n' ' ')"
    fi
    [ $differ -ne $before ] || echo "same $file: $((lines)) lines"
done
# What only the building of a library asks (35.4): that there are exports.
if [ $whole = yes ]; then
    printf 'fn main() {\n}\n' > "$temp/main.chi"
    printf 'fn f() {\n}\nfn g() {\n    f(1)\n}\n' > "$temp/none.chi"
    printf 'import a\nfn f() {\n    a.g()\n}\n' > "$temp/import.chi"
    printf 'pub fn g() {\n}\n' > "$temp/a.chi"
    for name in main none import; do
        .tools/chidoli build --library "$temp/$name.chi" -o "$temp/none.o" > /dev/null 2> "$temp/message"
        MAIN=$temp/$name.chi awk -f test/places.awk "$temp/message" > "$temp/want"
        "$compile" --library "$temp/$name.chi" > "$temp/got" 2>&1
        grep -q E3013 "$temp/want" && cmp -s "$temp/want" "$temp/got" ||
            fail "$name.chi: $(diff "$temp/want" "$temp/got" | tr '\n' ' ')"
    done
fi
echo "libraries $count, differ $differ"
[ $differ -eq 0 ] && [ $count -gt 0 ]
