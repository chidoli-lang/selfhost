#!/bin/sh
# Checks the tree against the official compiler: `parse --parens` puts every
# operation in parentheses, and the new program must give the same C as the old
# one, but for the columns. Run it in the sandbox, after build.sh. It takes every
# program in .tools/tests: each .chi file outside of the folders with several
# modules, and in those `main.chi`, with all files of the folder changed. With
# arguments: these programs.
#
# The number of tokens in the source seems to decide how many large constants the C
# initializes in place: with more statements anywhere in a file, more of them are, and
# with a longer comment not. The parentheses are tokens too. So programs with another C
# are compared once more with the same long function at the end of both: then all
# constants are initialized in place.
#
# The C compiler is a script that fails: `chidoli build` has written the C before.
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
root=$PWD
chidoli=${CHIDOLI:-$root/.tools/chidoli}
parse=${PARSE:-out/parse}

# A place in a call of a runtime function or macro ends in the line and the
# column: `, 6, 14)`, `, 6, 14, "...` or `, 6, 14, chd_ovf)`.
# The compiler breaks a line of C after 4,000 characters, the digits of the columns
# included, with a `#line` that gives the same number again: such breaks are taken
# out.
blank_columns() {
    sed -E 's/(, [0-9]+, )[0-9]+(\)|, "|, chd_[a-z]+\))/\1C\2/g' "$1" | awk '
        # `next_line` is the number of the next line for `#line`.
        /^#line [0-9]+$/ && $2 == next_line - 1 { joined = 1; next_line--; next }
        { printf "%s%s", (NR == 1 ? "" : joined ? " " : "\n"), $0; joined = 0; next_line++ }
        /^#line / { next_line = $2 }
        END { print "" }'
}

# emit <folder> <main file> <C file>: as a library, if the program is one.
emit() {
    library=
    if grep -Eq '^export "[^"]*"[[:space:]]*(//.*)?$' "$1/$2"; then library=--library; fi
    (cd "$1" && CC=$PARENS_TEMP/no_cc "$chidoli" build $library --no-cache "$2" -o x.out --emit-c "$3") > "$3.message" 2>&1
}

# same_c <folder>: whether old.c and new.c in it are equal but for the columns.
same_c() {
    blank_columns "$1/old.c" > "$1/old.blank"
    blank_columns "$1/new.c" > "$1/new.blank"
    cmp -s "$1/old.blank" "$1/new.blank"
}

lengthen() {
    awk 'BEGIN { print "\n\nfn long_for_the_constants() {"; for (i = 0; i < 1000; i++) print "    print(1)"; print "}" }' >> "$1"
}

if [ "${1:-}" = --part ]; then
    shift
    part=$(mktemp -d "$PARENS_TEMP/part.XXXXXX") || exit 1
    for file; do
        now=$(mktemp -d "$part/now.XXXXXX") || exit 1
        mkdir "$now/old" "$now/new"
        name=${file##*/}
        from=${file%/*}
        case $file in
        .tools/tests/*/*/*) (cd "$from" && find . -name '*.chi') > "$now/names" ;;
        *) echo "$name" > "$now/names" ;;
        esac
        problem=
        while IFS= read -r module; do
            mkdir -p "$(dirname "$now/old/$module")" "$(dirname "$now/new/$module")"
            cp "$from/$module" "$now/old/$module"
        done < "$now/names"
        emit "$now/old" "$name" "$now/old.c"
        if [ ! -s "$now/old.c" ]; then
            if grep -q '^error\[E' "$now/old.c.message"; then
                echo "does not build: $(sed -n 's/^error\[\(E[0-9]*\)\].*/\1/p' "$now/old.c.message" | head -n 1) $file" >> "$PARENS_TEMP/rejected"; echo "does not build"
            else
                echo "DIFFERS $file: no C and no error: $(head -n 1 "$now/old.c.message")"
            fi
            continue
        fi
        while IFS= read -r module; do
            "$parse" --parens "$now/old/$module" > "$now/new/$module" 2>&1 || problem="parse failed for $module"
        done < "$now/names"
        if [ -z "$problem" ]; then
            emit "$now/new" "$name" "$now/new.c"
            if grep -q '^error\[E9001\].*: more than 256 open brackets$' "$now/new.c.message"; then
                # Not a difference, but not compared either.
                echo "TOO DEEP with its parentheses: $file"
                continue
            elif [ ! -s "$now/new.c" ]; then
                problem="new file: $(head -n 1 "$now/new.c.message")"
            else
                again=
                if ! same_c "$now"; then
                    again=" (compared with a long function)"
                    lengthen "$now/old/$name"
                    lengthen "$now/new/$name"
                    rm -f "$now/old.c" "$now/new.c"
                    emit "$now/old" "$name" "$now/old.c"
                    emit "$now/new" "$name" "$now/new.c"
                    if [ ! -s "$now/old.c" ] || [ ! -s "$now/new.c" ]; then
                        problem="no C with a long function"
                    elif ! same_c "$now"; then
                        problem="C: $(diff "$now/old.blank" "$now/new.blank" | cut -c 1-300 | head -n 4 | tr '\n' ' ')"
                    fi
                fi
            fi
        fi
        if [ -n "$problem" ]; then
            echo "DIFFERS $file: $problem"
        elif cmp -s "$now/old/$name" "$now/new/$name"; then
            echo "same C, but the file has no operation"
        else
            echo "same C$again"
            [ -z "$again" ] || echo "$file" >> "$PARENS_TEMP/again"
        fi
        rm -rf "${now:?}"
    done
    exit 0
fi

PARENS_TEMP=$(mktemp -d) || exit 1
export PARENS_TEMP
trap 'rm -rf "${PARENS_TEMP:?}"' EXIT
printf '#!/bin/sh\nexit 1\n' > "$PARENS_TEMP/no_cc"
chmod +x "$PARENS_TEMP/no_cc"
if [ $# -gt 0 ]; then
    printf '%s\n' "$@" > "$PARENS_TEMP/files"
else
    { find .tools/tests -mindepth 2 -maxdepth 2 -name '*.chi'; find .tools/tests -mindepth 3 -name main.chi; } | sort > "$PARENS_TEMP/files"
fi
tr '\n' '\0' < "$PARENS_TEMP/files" | xargs -0 -n 40 -P 8 test/parens.sh --part > "$PARENS_TEMP/results"

grep -E '^(DIFFERS|TOO DEEP)' "$PARENS_TEMP/results" | sort
grep -v '^DIFFERS' "$PARENS_TEMP/results" | sed 's/^\(TOO DEEP[^:]*\):.*/\1/' | sort | uniq -c
sed 's/^/compared with a long function: /' "$PARENS_TEMP/again" 2> /dev/null | sort
# A program that does not build should be a test of an error.
grep -vE '_e[0-9]{4}|/fmt' "$PARENS_TEMP/rejected" 2> /dev/null | sort
files=$(wc -l < "$PARENS_TEMP/files")
results=$(wc -l < "$PARENS_TEMP/results")
differ=$(grep -c '^DIFFERS' "$PARENS_TEMP/results")
echo "programs $((files)), results $((results)), differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
