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

# Types inside each other, up to the 1,000 of 12.6, and one more; also in the other order.
{ printf 'struct S0 {\n    a: [2]i32\n}\n'
  awk 'BEGIN { for (i = 1; i < 999; i++) printf "struct S%d {\n    a: S%d\n}\n", i, i - 1 }'; } > "$EDGE_TEMP/structs"
{ awk 'BEGIN { for (i = 998; i > 0; i--) printf "struct S%d {\n    a: S%d\n}\n", i, i - 1 }'
  printf 'struct S0 {\n    a: [2]i32\n}\n'; } > "$EDGE_TEMP/structs_reverse"
for order in structs structs_reverse; do
    { cat "$EDGE_TEMP/$order"; printf 'fn f(x: S998) -> S998 {\n    return copy(x)\n}\nfn main() {\n    var x: S998 = zeroed()\n    x'
      repeat .a 999; printf '[1] = 5\n    var y = f(copy(x))\n    y'; repeat .a 999; printf '[0] = 6\n    print(x'
      repeat .a 999; printf '[0])\n    print(y'; repeat .a 999; printf '[1])\n}\n'; } > "$edge/${order}_1000.chi"
done
{ cat "$EDGE_TEMP/structs"; printf 'struct T {\n    a: S998\n}\nfn main() {}\n'; } > "$edge/structs_1001.chi"
{ cat "$EDGE_TEMP/structs"; printf 'fn f(a: ref [1]S998) {}\nfn main() {}\n'; } > "$edge/structs_array_1001.chi"
{ awk 'BEGIN { for (i = 0; i < 59999; i++) printf "struct S%d {\n    a: S%d\n}\n", i, i + 1 }'
  printf 'struct S59999 {\n    a: S0\n}\nfn main() {}\n'; } > "$edge/structs_cycle.chi"
{ echo '    let i = 0'; printf '    var a: '; repeat '[1]' 240; echo 'i32 = zeroed()'
  repeat "    a$(repeat '[i]' 240) += 1\n" 20; printf '    print(a'; repeat '[i]' 240; echo ')'; } | body indexes_240
{ printf '    var a: '; repeat '[2]' 22; echo 'i32 = zeroed()'; printf '    a'; repeat '[1]' 22; echo ' = 5'
  printf '    print(a'; repeat '[1]' 22; echo ')'; } | body array_16m_nested
{ echo '    let v: i32 = 3'; printf '    let a: '; repeat '[1]' 200; printf 'i32 = '; repeat '[' 200; printf v; repeat ']' 200
  printf '\n    print(a'; repeat '[0]' 200; echo ')'; } | body literals_200
{ printf 'let a: '; repeat '[2]' 14; printf 'i32 = '; repeat 'filled(' 14; printf 7; repeat ')' 14
  printf '\nfn main() {\n    print(a'; repeat '[1]' 14; printf ')\n}\n'; } > "$edge/constant_nested.chi"
# Arrays of 16 MiB, and one byte more; constants of 64 MiB, and one byte more.
printf '%s\n' 'fn sum(b: ref [16777216]u8) -> i64 {' '    var n = 0' '    for i in 0..b.len {' '        n += i64(b[i])' \
    '    }' '    return n' '}' 'fn main() {' '    var a: [16777216]u8 = filled(7)' '    a[16777215] = 9' \
    '    print(sum(a))' '}' > "$edge/array_16m.chi"
echo '    var a: [16777217]u8 = filled(7)' | body array_16m_wrong
printf '%s\n' 'fn f(x: ref [16777216]u8) -> [16777216]u8 {' '    return copy(x)' '}' 'fn main() {' '    let a = f(zeroed())' \
    '    print(a[3])' '    let b = f(a)' '    print(b[3])' '}' > "$edge/array_16m_returned.chi"
for more in '' 'let e = true'; do
    printf '%s\n' 'let a: [16777216]u8 = filled(3)' 'let b: [16777216]u8 = copy(a)' 'let c: [16777216]u8 = copy(b)' \
        'let d: [16777216]u8 = zeroed()' "$more" 'fn main() {' '    print(c[16777215])' '    print(d[1])' '}' \
        > "$edge/constants_64m${more:+_wrong}.chi"
done
# Many constants, that need each other in both orders and in a circle.
awk 'BEGIN { print "let c0 = 1"; for (i = 1; i < 100000; i++) printf "let c%d = c%d + 1\n", i, i - 1
    print "fn main() {\n    print(c99999)\n}" }' > "$edge/constants_100000.chi"
awk 'BEGIN { for (i = 99999; i > 0; i--) printf "let c%d = c%d + 1\n", i, i - 1
    print "let c0 = 1\nfn main() {\n    print(c99999)\n}" }' > "$edge/constants_100000_reverse.chi"
awk 'BEGIN { for (i = 0; i < 99999; i++) printf "let c%d = c%d + 1\n", i, i + 1
    print "let c99999 = c0 + 1\nfn main() {}" }' > "$edge/constants_cycle.chi"
# Many fields, elements, types and places.
{ echo 'struct S {'; repeat '    f#: u8\n' 65536; printf '}\nfn main() {\n    var s: S = zeroed()\n    s.f65535 = 4\n    print(s.f65535)\n}\n'
} > "$edge/fields_65536.chi"
{ echo 'struct S {'; repeat '    f#: u8\n' 20000; printf '}\nfn main() {\n    let v: u8 = 3\n    let s = S{f0: v'
  awk 'BEGIN { for (i = 1; i < 20000; i++) printf ", f%d: v", i }'; printf '}\n    print(s.f19999)\n}\n'; } > "$edge/fields_literal.chi"
{ printf 'let s: [65536]f64 = ['; repeat '#.5, ' 65535; printf '0.25]\nfn main() {\n    print(s[65534])\n    print(s[65535])\n}\n'
} > "$edge/elements_65536.chi"
{ printf '    let s: [65537]i32 = ['; repeat '#, ' 65536; echo '0]'; } | body elements_65537
{ echo '    let v = 3'; printf '    let s: [30000]i64 = ['; repeat 'v, ' 29999; echo 'v + 1]'; echo '    print(s[29999])'; } | body elements_values
{ awk 'BEGIN { for (i = 1; i < 30000; i++) printf "fn g%d(a: ref [%d]i32) {}\n", i, i }'; echo 'fn main() {}'; } > "$edge/array_types.chi"
{ awk 'BEGIN { for (i = 1; i < 4000; i++) printf "let c%d: [%d][1][2][3]u8 = zeroed()\n", i, i }'
  printf 'fn main() {\n    print(c3999[3998][0][1][2])\n}\n'; } > "$edge/array_types_nested.chi"
{ printf '    print("'; repeat 'a\\n\\u{1F600}?' 100000; echo '")'; } | body string_long
# Close to 1,000,000 tokens, or with many borrows in one call.
{ printf 'fn f(a: mut i32, b: mut i32) {}\nfn main() {\n    var a: i32 = 0\n    var b: i32 = 0\n'
  repeat '    f(mut a, mut b)\n' 110000; echo '}'; } > "$edge/long_mut.chi"
{ echo 'struct P {'; repeat '    f#: i32\n' 30000; printf '}\nfn f(z: mut i32'; repeat ', a#: mut i32' 30000
  printf ') {}\nfn main() {\n    var p: P = zeroed()\n    var z: i32 = 0\n    f(mut z'; repeat ', mut p.f#' 30000; printf ')\n}\n'
} > "$edge/long_mut_fields.chi"
sed 's/mut p.f29999)/mut p.f7)/' "$edge/long_mut_fields.chi" > "$edge/mut_fields_wrong.chi"
{ printf '    let i = 0\n    var a: [1][1][1][1]i64 = zeroed()\n'; repeat '    a[i][i][i][i] = a[i][i][i][i]\n' 38000; } | body long_indexes
{ printf 'struct P {\n    x: i64\n    y: [2]i64\n}\nfn main() {\n    let v = 1\n    var p: P = zeroed()\n'
  repeat '    p = P{x: v, y: [v, v]}\n' 50000; echo '}'; } > "$edge/long_structs.chi"
{ printf '    var p: [2]i64 = zeroed()\n    var q: [2]i64 = zeroed()\n'; repeat '    p = copy(q)\n    q = filled(1)\n' 71000; } | body long_copies
{ repeat 'let c#: [1][1]f64 = [[-1.0e-300]]\n' 47000; echo 'fn main() {}'; } > "$edge/long_constants.chi"
{ repeat 'let a#: [1]f64 = filled(0.1)\nlet b#: [2][1]f64 = filled(copy(a#))\n' 28000; echo 'fn main() {}'; } > "$edge/long_constants_made.chi"
{ echo '    let s = "a"'; repeat '    print(s[0])\n    print("")\n' 83000; } | body long_strings
{ repeat 'struct S# {\n    a: u8\n}\n' 90000; echo 'fn main() {}'; } > "$edge/long_struct_types.chi"
{ repeat 'type T# = distinct u8\n' 150000; echo 'fn main() {}'; } > "$edge/long_distinct_types.chi"

{ find test/programs -name '*.chi'; find "$edge" -name '*.chi'; } | sort > "$EDGE_TEMP/files"
tr '\n' '\0' < "$EDGE_TEMP/files" | xargs -0 -n 1 -P 6 test/compile_edge.sh --part > "$EDGE_TEMP/results"
grep '^DIFFERS' "$EDGE_TEMP/results" | sort
grep -v '^DIFFERS' "$EDGE_TEMP/results" | sort | uniq -c
files=$(wc -l < "$EDGE_TEMP/files")
results=$(wc -l < "$EDGE_TEMP/results")
differ=$(grep -c '^DIFFERS' "$EDGE_TEMP/results")
echo "programs $((files)), results $((results)), differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
