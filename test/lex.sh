#!/bin/sh
# Compares out/lex with the official compiler. Run it in the sandbox, after
# build.sh. Without arguments: every .chi file in .tools/tests and every .in file
# in .tools/tests/16. With arguments: these files.
#
# `chidoli fmt --check` reports the errors of phases 1 to 3 (13.3). A lexical
# error must be the same here, by code, line and column. With any other result
# the lexer must accept the file, and its items are checked by lex_items.awk.
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
chidoli=${CHIDOLI:-.tools/chidoli}
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT

if [ $# -gt 0 ]; then
    printf '%s\n' "$@" > "$temp/files"
else
    { find .tools/tests -name '*.chi'; find .tools/tests/16 -name '*.in'; } | sort > "$temp/files"
fi

files=0 differ=0 accepted=0 lexical=0 later=0 limits=0
while IFS= read -r file; do
    files=$((files + 1))
    # fmt asks for a name that ends with .chi.
    cp "$file" "$temp/a.chi"
    "$chidoli" fmt --check "$temp/a.chi" > /dev/null 2> "$temp/official"
    status=$?
    IFS= read -r line < "$temp/official" || line=
    want=accept
    case $line in
    "error[E100"[1-9]"] "*) want=lexical ;;
    "error[E9001] "*)
        # The limits of 12.6 that are checked lexically, by the words of the message.
        case $line in
        *": source exceeds "* | *" tokens"* | *": identifier "* | *"open brackets"*) want=lexical ;;
        *) limits=$((limits + 1)); echo "limit of the parser: $file: ${line#*a.chi:}" ;;
        esac ;;
    "error["*) later=$((later + 1)) ;;
    "layout "* | "") ;;
    *) want=unknown ;;
    esac
    [ "$status" -le 1 ] || want=unknown

    "${LEX:-out/lex}" "$temp/a.chi" > "$temp/items" 2> "$temp/message"
    got=$?
    problem=
    if [ $want = unknown ]; then
        problem="the official compiler gives $status: $line"
    elif [ $want = lexical ]; then
        lexical=$((lexical + 1))
        code=${line#error[}
        place=${line#*a.chi:}
        column=${place#*:}
        expected="error ${code%%]*} ${place%%:*} ${column%%:*}"
        if [ $got -ne 1 ] || [ "$(cat "$temp/items")" != "$expected" ]; then
            problem="official: $expected, here ($got): $(head -n 1 "$temp/items" "$temp/message")"
        fi
    else
        accepted=$((accepted + 1))
        if [ $got -ne 0 ] || [ -s "$temp/message" ]; then
            problem="official: no lexical error, here ($got): $(cat "$temp/items" "$temp/message" | head -n 1)"
        else
            problem=$(awk -v source="$temp/a.chi" -f test/lex_items.awk "$temp/items" 2>&1) || problem="items: $problem"
        fi
    fi
    if [ -n "$problem" ]; then
        differ=$((differ + 1))
        echo "DIFFERS $file: $problem"
    fi
done < "$temp/files"

echo "files $files, with a lexical error $lexical, without $accepted (of these with a later error $later, a limit of the parser $limits)"
echo "differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ]
