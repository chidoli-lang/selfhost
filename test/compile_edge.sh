#!/bin/sh
# Compares out/compile with the official compiler itself, on programs that the tests do not
# have: the small ones in test/programs, and long and deep ones that are made here, up to
# the limits of 12.6. Run it in the sandbox, after build.sh.
#
# Where both report errors, all of them must be the same, so each function in these
# programs has one error at most (13.3). Where both accept a program, its output, exit code and
# stop must be the same. A program named long_* is only accepted by both: its C is too long to
# build.
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL
chidoli=${CHIDOLI:-.tools/chidoli}

if [ "${1:-}" = --part ]; then
    # One program: one line of result.
    file=$2
    part=$(mktemp -d "$EDGE_TEMP/part.XXXXXX") || exit 1
    # Leaves the errors, or the place of the stop, without the texts and the help.
    places() {
        sed -n -e 's/^\([a-z]*\)\[\([ER][0-9]*\)\] [^ ]*:\([0-9]*\):\([0-9]*\): .*/\1 \2 \3 \4/p' \
            -e 's/^more errors: /more /p' "$1"
    }
    long=no
    case $(basename "$file") in long_*) long=yes ;; esac
    if [ $long = yes ]; then
        "$chidoli" check "$file" > /dev/null 2> "$part/message"
    else
        "$chidoli" build "$file" -o "$part/official" > /dev/null 2> "$part/message"
    fi
    want=$?
    places "$part/message" > "$part/want"
    out/compile "$file" > "$part/a.c" 2> "$part/message"
    got=$?
    problem=
    # shellcheck disable=SC2086
    if [ $got -ne $want ]; then
        problem="exit code $got, official $want: $(head -c 300 "$part/want") $(cat "$part/a.c" "$part/message" | head -n 1 | head -c 300)"
    elif [ $got -ne 0 ]; then
        cmp -s "$part/want" "$part/a.c" || problem="$(diff "$part/want" "$part/a.c" | head -n 4 | tr '\n' ' ')"
    elif [ $long = yes ]; then
        :
    elif ! $EDGE_CC $EDGE_FLAGS "$part/a.c" -o "$part/a" -lm 2> "$part/message"; then
        problem="C: $(head -n 1 "$part/message")"
    elif [ -s "$part/message" ]; then
        problem="a warning for the C: $(head -n 1 "$part/message")"
    else
        for name in official a; do
            "$part/$name" > "$part/$name.out" 2> "$part/message"
            echo "exit $?" > "$part/$name.end"
            places "$part/message" >> "$part/$name.end"
        done
        cmp -s "$part/official.out" "$part/a.out" || problem="other output"
        cmp -s "$part/official.end" "$part/a.end" ||
            problem="$problem end: $(cat "$part/a.end") official: $(cat "$part/official.end")"
    fi
    rm -rf "${part:?}"
    if [ -n "$problem" ]; then
        echo "DIFFERS $(basename "$file"): $problem" | tr '\n' ' '
        echo
    elif [ $long = yes ]; then
        echo "both accept it"
    elif [ $got -eq 0 ]; then
        echo "the same run"
    else
        echo "the same errors"
    fi
    exit 0
fi

EDGE_CC=${CC:-clang}
EDGE_FLAGS=$(test/c_flags.sh "$EDGE_CC") || exit 1
EDGE_TEMP=$(mktemp -d) || exit 1
export EDGE_CC EDGE_FLAGS EDGE_TEMP
trap 'rm -rf "${EDGE_TEMP:?}"' EXIT
edge=$EDGE_TEMP/made
mkdir "$edge"

# repeat <text> <times>: `\n` in the text is an LF, `#` the number of the time.
repeat() {
    awk -v text="$1" -v times="$2" 'BEGIN {
        numbered = index(text, "#")
        for (i = 0; i < times; i++) { t = text; if (numbered) gsub(/#/, i, t); printf "%s", t }
    }'
}
# body <name>: a file with standard input as the statements of a function.
body() {
    { echo 'fn main() {'; cat; echo '}'; } > "$edge/$1.chi"
}

# Chains of operators, short for a program that is run, long for one with an error at the
# end: 1,000,000 tokens are the limit.
{ printf '    let a = 1\n    print(a'; repeat ' + a' 20000; echo ')'; } | body chain_plus
{ printf '    let a = 1\n    print(a'; repeat ' + a' 499980; echo ' + b)'; } | body chain_plus_wrong
{ printf '    let a = true\n    print(a'; repeat ' and a' 20000; echo ' and not a)'; } | body chain_and
{ printf '    print(1'; repeat ' + 1' 20000; echo ')'; } | body chain_literal
{ printf '    let a: u8 = 1'; repeat ' + 1' 499980; echo ' + 256'; } | body chain_literal_wrong
{ printf '    let a = 1\n    print(a'; repeat ' - (a' 250; repeat ')' 250; echo ')'; } | body parens
{ printf '    let a = 1\n    print('; repeat '-(' 250; printf a; repeat ')' 250; echo ')'; } | body minus_parens
{ printf '    let a = 1\n    print('; repeat 'i64(i32(' 125; printf a; repeat '))' 125; echo ')'; } | body calls
{ printf '    let a = true\n    print('; repeat 'not ' 256; echo 'a)'; } | body not_256
{ printf '    let a = 1\n    print('; repeat '- ' 255; echo 'a)'; } | body minus_255
{ printf '    print('; repeat '- ' 255; echo '1)'; } | body minus_literal
{ printf '    var a = 1\n    print('; repeat '(a == 1) == (' 200; printf 'a == 1'; repeat ')' 200; echo ')'; } | body equal
# Blocks inside each other, and side by side.
{ repeat 'if true {\n' 254; echo 'print(1)'; repeat '}\n' 254; } | body blocks_254
{ echo 'var n = 0'; repeat 'for i# in 0..1 {\n' 254; echo 'n += 1'; repeat '}\n' 254; echo 'print(n)'; } | body loops_254
{ echo 'let a = 7000'; printf 'if a == 0 {\n    print(0)\n}'
  repeat ' else if a == # {\n    print(#)\n}' 7500; echo; } | body else_if
{ echo 'let a = 7000'; printf 'if a == 0 {\n    print(0)\n}'
  repeat ' else if a == # {\n}' 140000; echo ' else {'; echo 'print(b)'; echo '}'; } | body else_if_wrong
{ repeat '    let a#: i64\n' 2000; repeat '    if true {\n        a# = #\n    } else {\n        a# = 1\n    }\n' 2000
  echo '    print(a1999)'; } | body variables
{ repeat '    var a#: i64\n' 100000; repeat '    a# = 1\n' 99999; echo '    print(a99999)'; } | body variables_wrong
# Literals with very many digits, just at and above the middle between two numbers.
{ printf '    print(1.00000000000000011102230246251565404236316680908203125'; repeat 0 100000; echo ')'
  printf '    print(1.00000000000000011102230246251565404236316680908203125'; repeat 0 100000; echo '1)'
  printf '    print(0.'; repeat 0 100000; echo '1)'
  printf '    let a: f32 = '; repeat 123456789 11111; echo 'e-99990'; echo '    print(a)'; } | body digits
# Many functions, names, parameters and errors.
{ echo 'fn f0(n: i64) -> i64 {'; echo '    return n'; echo '}'
  awk 'BEGIN { for (i = 1; i < 3000; i++) printf "fn f%d(n: i64) -> i64 {\n    return f%d(n + 1)\n}\n", i, i - 1 }'
  echo 'fn main() {'; echo '    print(f2999(0))'; echo '}'; } > "$edge/functions.chi"
for n in 20 21 22 60000; do
    { echo 'fn main() {'; echo '}'; repeat 'fn f#() {\n    print(x)\n}\n' $n; } > "$edge/errors_$n.chi"
done
{ printf 'fn f('; repeat 'a#: u8, ' 3000; echo ') -> u8 {'; echo '    return a2999'; echo '}'
  echo 'fn main() {'; printf '    print(f('; repeat '7, ' 3000; echo '))'; echo '}'; } > "$edge/parameters.chi"
# Close to 1,000,000 tokens, with the statements that give the longest C.
{ printf '    var a: u64 = 1\n    a = a'; repeat ' + a' 499980; echo; } | body long_plus
{ printf '    var a: u64 = 1\n    a = a'; repeat ' + 18446744073709551615' 130000; echo; } | body long_literals
{ printf '    var a = true\n    a = a'; repeat ' and a or a' 249990; echo; } | body long_logic
{ echo '    var a: u64 = 1'; repeat '    a <<= a\n' 249990; } | body long_assign
{ echo '    var a: u64 = 1'; repeat '    if a == a {}\n' 142800; } | body long_if
{ repeat 'for i in 1..2 {}\n' 111100; } | body long_for
{ repeat 'for {\nbreak\n}\n' 142000; } | body long_endless
{ repeat 'var a#: u8\n' 160000; } | body long_variables
{ repeat '    main()\n' 249990; } | body long_calls
{ printf 'fn f(a: u8) -> u8 {\nreturn a\n}\nfn main() {\nlet a = '; repeat 'f(' 250; echo '1'; repeat ')' 250
  repeat '\nassert(f(1) == f(f(f(1))))' 47000; printf '\n}\n'; } > "$edge/long_nested_calls.chi"
{ repeat 'fn f#(a: u8) {}\n' 83000; echo 'fn main() {}'; } > "$edge/long_functions.chi"
{ repeat 'fn f#() {}\n' 124000; echo 'fn main() {}'; } > "$edge/long_functions_empty.chi"
# The stack budget: how deep the same function can go with other frames (11.3). The count is
# printed before the call that stops.
for frame in '' 'let a: u8 = 1' 'var a = (n + 1) * 2 - n' 'let a = f32(n) * 0.5 < 3.0 and n > 2 or n < -(5)' \
    'for i in 0..1 {\n        var b = i\n        b += -7\n    }'; do
    name=budget_$(printf %s "$frame" | cksum | cut -d ' ' -f 1)
    { printf 'fn f(n: i64) {\n    %b\n' "$frame"; echo '    if n % 100 == 0 {'; echo '        print(n)'; echo '    }'
      echo '    f(n + 1)'; echo '}'; echo 'fn main() {'; echo '    f(0)'; echo '}'; } > "$edge/$name.chi"
done
# Two of them near the end tell the cost to the byte.
for n in 0 1 2 3 4 5 6 7 8 9; do
    { echo 'fn f(n: i64) -> i64 {'; echo '    if n == 0 {'; echo '        return 0'; echo '    }'
      echo '    return 1 + f(n - 1)'; echo '}'; echo 'fn g(n: i64) {'
      repeat '    let a#: u8 = 1\n' "$n"; echo '    print(n)'; echo '    g(n + 1)'; echo '}'
      echo 'fn main() {'; echo '    print(f(200000))'; echo '    g(0)'; echo '}'; } > "$edge/bytes_$n.chi"
done

{ find test/programs -name '*.chi'; find "$edge" -name '*.chi'; } | sort > "$EDGE_TEMP/files"
tr '\n' '\0' < "$EDGE_TEMP/files" | xargs -0 -n 1 -P 6 test/compile_edge.sh --part > "$EDGE_TEMP/results"
grep '^DIFFERS' "$EDGE_TEMP/results" | sort
grep -v '^DIFFERS' "$EDGE_TEMP/results" | sort | uniq -c
files=$(wc -l < "$EDGE_TEMP/files")
results=$(wc -l < "$EDGE_TEMP/results")
differ=$(grep -c '^DIFFERS' "$EDGE_TEMP/results")
echo "programs $((files)), results $((results)), differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
