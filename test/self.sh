#!/bin/sh
# Shows that the compiler compiles itself. Run it in the sandbox, after build.sh.
#
#   test/self.sh [-s <k>/<n>]            the three stages, and the same bytes for all files of the tests
#   test/self.sh --run <script> [...]    another test script with the programs of stage 2
#
# Stage 1 is what build.sh makes: lex, parse, format and compile from src/, by the official compiler. Stage 2 is the same
# source compiled by compile of stage 1, and stage 3 by compile of stage 2. The C that stage 2 writes for the four
# programs must be the C that stage 1 writes, so stage 3 is stage 2.
#
# Each of the four programs of stage 2 must then write the same bytes as that of stage 1, with the same exit code.
# Without `--run` that is for the files of src/, of the official tests and of test/, each alone and as a main file; -s
# takes only one of n shares of them (test/share.sh). With `--run` it is for every file that the script makes: it gets
# programs that run both stages and end with 4 if they differ. So the script also compares stage 2 with the official
# compiler.
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL

if [ "${1:-}" = --both ]; then
    # Both versions of the program $2, for a script.
    name=$2
    shift 2
    part=$(mktemp -d "$SELF_TEMP/both.XXXXXX") || exit 4
    "out/$name" "$@" > "$part/1" 2> "$part/message1"
    code=$?
    "$SELF_TEMP/2/$name" "$@" > "$part/2" 2> "$part/message2"
    if [ $? -eq $code ] && cmp -s "$part/1" "$part/2" && cmp -s "$part/message1" "$part/message2"; then
        cat "$part/message1" >&2
        cat "$part/1"
    else
        echo "$name $*" >> "$SELF_TEMP/differ"
        echo "the two stages differ"
        code=4
    fi
    rm -rf "${part:?}"
    exit $code
fi
if [ "${1:-}" = --part ]; then
    shift
    for file; do
        for name in lex parse format compile "compile --check" "compile --library" "compile --header"; do
            # Only a file with exports is a library.
            case $name in *-library | *-header) grep -q '^export' "$file" || continue ;; esac
            # shellcheck disable=SC2086
            test/self.sh --both $name "$file" > /dev/null 2>&1
            # Each ends with 0 to 3.
            [ $? -lt 4 ] || echo "$name $file" >> "$SELF_TEMP/differ"
            echo "compared $name" >> "$SELF_TEMP/done.$$"
        done
    done
    exit 0
fi

share=1/1
run=no
while [ $# -gt 0 ]; do
    case $1 in
    -s) share=$2; shift ;;
    --run) run=yes; shift; break ;;
    *) echo "self.sh: unknown argument $1" >&2; exit 2 ;;
    esac
    shift
done
cc=${CC:-clang}
flags=$(test/c_flags.sh "$cc") || exit 1
SELF_TEMP=$(mktemp -d) || exit 1
export SELF_TEMP
trap 'rm -rf "${SELF_TEMP:?}"' EXIT
: > "$SELF_TEMP/differ"

# stage <n> <compiler>: builds the four programs as build.sh does, with this compiler.
stage() {
    stage=$SELF_TEMP/$1
    mkdir "$stage"
    for name in lex parse format compile; do
        "$2" --header "src/${name}_main.chi" > "$stage/$name.h" && "$2" --library "src/${name}_main.chi" > "$stage/$name.c" ||
            { echo "stage $1 of $name: $(head -n 1 "$stage/$name.c")"; exit 1; }
        # shellcheck disable=SC2086
        "$cc" $flags -c "$stage/$name.c" -o "$stage/${name}_main.o" &&
            "$cc" -std=c11 -O2 -Wall -Wextra -Werror -I "$stage" "src/$name.c" "$stage/${name}_main.o" -o "$stage/$name" || exit 1
    done
}
stage 2 out/compile
if [ $run = yes ]; then
    for name in lex parse format compile; do
        printf '#!/bin/sh\nexec test/self.sh --both %s "$@"\n' $name > "$SELF_TEMP/$name"
        chmod +x "$SELF_TEMP/$name"
    done
    LEX=$SELF_TEMP/lex PARSE=$SELF_TEMP/parse FORMAT=$SELF_TEMP/format COMPILE=$SELF_TEMP/compile "$@"
    code=$?
    sort -u "$SELF_TEMP/differ" | sed 's/^/DIFFERS /'
    echo "stages that differ: $(sort -u "$SELF_TEMP/differ" | wc -l | tr -d ' ')"
    [ $code -eq 0 ] && [ ! -s "$SELF_TEMP/differ" ]
    exit
fi
stage 3 "$SELF_TEMP/2/compile"
for name in lex parse format compile; do
    cmp "$SELF_TEMP/2/$name.c" "$SELF_TEMP/3/$name.c" || echo "the C of $name" >> "$SELF_TEMP/differ"
    cmp "$SELF_TEMP/2/$name.h" "out/$name.h" || echo "the header of $name" >> "$SELF_TEMP/differ"
done
find src .tools/tests test -name '*.chi' | sort | test/share.sh "$share" > "$SELF_TEMP/files" || exit 2
tr '\n' '\0' < "$SELF_TEMP/files" | xargs -0 -n 20 -P 4 test/self.sh --part
sort -u "$SELF_TEMP/differ" | sed 's/^/DIFFERS /'
cat "$SELF_TEMP"/done.* | sort | uniq -c
files=$(wc -l < "$SELF_TEMP/files")
differ=$(sort -u "$SELF_TEMP/differ" | wc -l)
# Each file is given to the lexer, the parser, the formatter and the compiler.
lexed=$(cat "$SELF_TEMP"/done.* | grep -c ' lex$')
echo "files $((files)), stage 3 and stage 2 $([ "$differ" -eq 0 ] && echo the same || echo different), differ $((differ))"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$lexed" -eq "$files" ]
