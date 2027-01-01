#!/bin/sh
# Compares the errors of out/parse with the official compiler. Run it in the
# sandbox, after build.sh. Without arguments: every .chi file in .tools/tests and
# every .in file in .tools/tests/16. With `-l <list>`: the files named in it, one
# in a line.
#
# `chidoli fmt --check` reports exactly the errors of phases 1 to 3 (13.3, 16.3).
# Code, line and column must be the same here. A file without such an error must
# be accepted, and its tree is checked by tree_items.awk.
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
chidoli=${CHIDOLI:-.tools/chidoli}

if [ "${1:-}" = --part ]; then
    # A part of the files, given as arguments: one line of result for each.
    shift
    part=$(mktemp -d "$PARSE_TEMP/part.XXXXXX") || exit 1
    for file; do
        # fmt asks for a name that ends with .chi.
        cp "$file" "$part/a.chi"
        "$chidoli" fmt --check "$part/a.chi" > /dev/null 2> "$part/official"
        status=$?
        IFS= read -r line < "$part/official" || line=
        case $line in
        "error["*)
            code=${line#error[}
            place=${line#*a.chi:}
            column=${place#*:}
            want="error ${code%%]*} ${place%%:*} ${column%%:*}" ;;
        "layout "* | "") want=accept ;;
        *) want=unknown ;;
        esac
        [ "$status" -le 1 ] || want=unknown

        "${PARSE:-out/parse}" "$part/a.chi" > "$part/tree" 2> "$part/message"
        got=$?
        result=accepted problem=
        if [ "$want" = unknown ]; then
            problem="the official compiler gives $status: $line"
        elif [ "$want" != accept ]; then
            result="error ${code%%]*}"
            if [ $got -ne 1 ] || [ "$(head -c 200 "$part/tree")" != "$want" ]; then
                problem="official: $want, here ($got): $(cat "$part/tree" "$part/message" | head -n 1)"
            fi
        elif [ $got -ne 0 ] || [ -s "$part/message" ]; then
            problem="official: accepted, here ($got): $(cat "$part/tree" "$part/message" | head -n 1)"
        else
            "${LEX:-out/lex}" "$part/a.chi" > "$part/items"
            problem=$(awk -v items="$part/items" -f test/tree_items.awk "$part/tree" 2>&1) || problem="tree: $problem"
        fi
        if [ -n "$problem" ]; then
            echo "DIFFERS $file: $problem"
        else
            echo "$result"
        fi
    done
    exit 0
fi

PARSE_TEMP=$(mktemp -d) || exit 1
export PARSE_TEMP
trap 'rm -rf "${PARSE_TEMP:?}"' EXIT
if [ "${1:-}" = -l ]; then
    cp "$2" "$PARSE_TEMP/files"
else
    { find .tools/tests -name '*.chi'; find .tools/tests/16 -name '*.in'; } | sort > "$PARSE_TEMP/files"
fi
tr '\n' '\0' < "$PARSE_TEMP/files" | xargs -0 -n 40 -P 8 test/parse.sh --part > "$PARSE_TEMP/results"

grep '^DIFFERS' "$PARSE_TEMP/results" | sort
echo "the same from both:"
grep -v '^DIFFERS' "$PARSE_TEMP/results" | sort | uniq -c
files=$(wc -l < "$PARSE_TEMP/files")
results=$(wc -l < "$PARSE_TEMP/results")
differ=$(grep -c '^DIFFERS' "$PARSE_TEMP/results")
echo "files $((files)), results $((results)), differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
