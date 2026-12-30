#!/bin/sh
# Compares the output of out/format with the official formatter. Run it in the
# sandbox, after build.sh. Without arguments: every .chi file in .tools/tests and
# every .in file in .tools/tests/16. With `-l <list>`: the files named in it, one
# in a line.
#
# `chidoli fmt` changes a copy. The output here must be equal to it byte for byte,
# or the error must have the same code, line and column. Formatting the output
# again must change nothing.
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
chidoli=${CHIDOLI:-.tools/chidoli}
# Another program can stand here, to see whether this test can fail.
format=${FORMAT:-out/format}

if [ "${1:-}" = --part ]; then
    # A part of the files, given as arguments: one line of result for each.
    shift
    part=$(mktemp -d "$FORMAT_TEMP/part.XXXXXX") || exit 1
    for file; do
        # fmt asks for a name that ends with .chi, and may give the file a new name.
        rm -f "$part/a.chi"
        cp "$file" "$part/a.chi"
        "$chidoli" fmt "$part/a.chi" > /dev/null 2> "$part/official"
        status=$?
        IFS= read -r line < "$part/official" || line=
        "$format" "$file" > "$part/text" 2> "$part/message"
        got=$?
        result= problem=
        case $status:$line in
        0:)
            if [ $got -ne 0 ] || [ -s "$part/message" ]; then
                problem="official: formatted, here ($got): $(cat "$part/message" "$part/text" | head -c 200 | head -n 1)"
            elif ! cmp "$part/a.chi" "$part/text" > "$part/place" 2>&1; then
                problem="another layout: $(sed 's/.* differ: //' "$part/place")"
            elif ! "$format" "$part/text" > "$part/again" 2>&1 || ! cmp -s "$part/text" "$part/again"; then
                problem="formatting again changes the output"
            elif cmp -s "$file" "$part/text"; then
                result="canonical before"
            else
                result="changed"
            fi ;;
        1:"error["*)
            code=${line#error[}
            place=${line#*a.chi:}
            column=${place#*:}
            want="error ${code%%]*} ${place%%:*} ${column%%:*}"
            result="error ${code%%]*}"
            echo "$want" > "$part/want"
            if [ $got -ne 1 ] || ! cmp -s "$part/want" "$part/text"; then
                problem="official: $want, here ($got): $(cat "$part/message" "$part/text" | head -c 200 | head -n 1)"
            fi ;;
        *)
            problem="the official formatter gives $status: $line" ;;
        esac
        if [ -n "$problem" ]; then
            echo "DIFFERS $file: $problem"
        else
            echo "$result"
        fi
    done
    exit 0
fi

FORMAT_TEMP=$(mktemp -d) || exit 1
export FORMAT_TEMP
trap 'rm -rf "${FORMAT_TEMP:?}"' EXIT
if [ "${1:-}" = -l ]; then
    cp "$2" "$FORMAT_TEMP/files"
else
    { find .tools/tests -name '*.chi'; find .tools/tests/16 -name '*.in'; } | sort > "$FORMAT_TEMP/files"
fi
tr '\n' '\0' < "$FORMAT_TEMP/files" | xargs -0 -n 40 -P 8 test/format.sh --part > "$FORMAT_TEMP/results"

grep '^DIFFERS' "$FORMAT_TEMP/results" | sort
echo "the same from both:"
grep -v '^DIFFERS' "$FORMAT_TEMP/results" | sort | uniq -c
files=$(wc -l < "$FORMAT_TEMP/files")
results=$(wc -l < "$FORMAT_TEMP/results")
differ=$(grep -c '^DIFFERS' "$FORMAT_TEMP/results")
echo "files $((files)), results $((results)), differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
