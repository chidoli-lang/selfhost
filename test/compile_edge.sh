#!/bin/sh
# Compares out/compile with the official compiler itself, on programs that the tests do not
# have: the small ones in test/programs, those in test/small_programs.txt and test/small_modules.txt, and long and deep ones that are made here, up to
# the limits of 12.6. Run it in the sandbox, after build.sh.
#
# Where both report errors, all of them must be the same, so each function in these
# programs has one error at most (13.3). Where both accept a program, its output, exit code and
# stop must be the same. A program named long_* is only accepted by both: its C is too long to
# build. A program written by hand that gives only E3006, only E2006 or more than 20 errors is a
# difference too: a part of it would not be tested. The programs in test/programs, those of test/stops.txt
# and grid_run_* run a second time with sanitizers.
#
# For each program out/compile may take a minute of processor time. It needs less than a second, unless its time grows with the
# square of something.
#
# COMPILE is another compiler to test than out/compile.
#
#   -s <k>/<n>   only one of n shares (test/share.sh)
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL
chidoli=${CHIDOLI:-.tools/chidoli}

if [ "${1:-}" = --part ]; then
    # One program: one line of result.
    file=$2
    part=$(mktemp -d "$EDGE_TEMP/part.XXXXXX") || exit 1
    places() {
        MAIN=$main awk -f test/places.awk "$1"
    }
    main=$file
    [ ! -d "$file" ] || main=$file/main.chi
    long=no
    case $(basename "$file") in long_*) long=yes ;; esac
    if [ $long = yes ]; then
        "$chidoli" check "$main" > /dev/null 2> "$part/message"
    else
        "$chidoli" build "$main" -o "$part/official" > /dev/null 2> "$part/message"
    fi
    want=$?
    # `build` makes a program, which needs a `main`. A file with exports needs none in a check (35.4).
    purpose=
    if [ $want -ne 0 ] && grep -q '^export "' "$main"; then
        purpose=--check
        "$chidoli" check "$main" > /dev/null 2> "$part/message"
        want=$?
    fi
    places "$part/message" > "$part/want"
    # shellcheck disable=SC2086
    (ulimit -t 60; exec "${COMPILE:-out/compile}" $purpose "$main") > "$part/a.c" 2> "$part/message"
    got=$?
    problem=
    codes=$(sed -n 's/^error \(E[0-9]*\) .*/\1/p' "$part/want" | sort -u | tr '\n' ' ')
    # The name of a program that has errors says it. All others are there to run.
    case $file in
    test/programs/*wrong* | test/programs/*doubtful* | test/programs/*unknown* | test/programs/cycles_* | \
        test/programs/*_twice* | test/programs/distinct_brackets* | test/programs/limit_after* | \
        test/programs/misplaced_* | test/programs/values_missing* | test/programs/written_outside*)
        if [ $want -eq 0 ]; then problem="has no errors"; fi ;;
    test/programs/*) if [ $want -ne 0 ]; then problem="does not run: $codes"; fi ;;
    esac
    case $file in
    */stops_* | */grid_run_*) if [ $want -ne 0 ]; then problem="does not run: $codes"; fi ;;
    esac
    # An error of an earlier phase would hide what these chains are for.
    case $file in
    */noalloc_chain_*) if [ "$codes" != "E5018 " ]; then problem="not only E5018: $codes"; fi ;;
    esac
    case $file in
    test/programs/* | */small_* | */grid_*)
        # With only a missing `main`, only a statement in a wrong place, or errors
        # after the 20th, a part of what they are for is not tested.
        case $codes in
        "E3006 " | "E2006 ") problem="only $codes: it does not test its subject" ;;
        esac
        # An error of phases 1 to 3 hides those of all other functions.
        case "$file $codes" in
        */grid_fields_syntax_*) ;;
        # A swizzle that is written to is found with its type, so this error hides nothing there.
        */grid_vector_places_*" E3"*" E5008"*) ;;
        */grid_*" E1"* | */grid_*" E2"* | */grid_*" E5008"*) problem="an error in the syntax: $codes" ;;
        esac
        if grep -q '^more' "$part/want"; then problem="more errors than are reported"; fi
        ;;
    esac
    # shellcheck disable=SC2086
    if [ $long = yes ] && [ $want -ne 0 ]; then problem="not accepted: $codes"; fi
    if [ -n "$problem" ]; then
        :
    elif [ $got -ne $want ]; then
        problem="exit code $got, official $want: $(head -c 300 "$part/want") $(cat "$part/a.c" "$part/message" | head -n 1 | head -c 300)"
    elif [ $got -ne 0 ]; then
        cmp -s "$part/want" "$part/a.c" || problem="$(diff "$part/want" "$part/a.c" | head -n 4 | tr '\n' ' ')"
    elif [ $long = yes ] || [ -n "$purpose" ]; then
        :
    elif ! CC=$EDGE_CC CC_FLAGS=$EDGE_FLAGS ./cc.sh "$part/a.c" -o "$part/a" 2> "$part/message"; then
        problem="C: $(head -n 1 "$part/message")"
    elif [ -s "$part/message" ]; then
        problem="a warning for the C: $(head -n 1 "$part/message")"
    else
        compared=a
        # What sanitizers see is not always seen in a result: a pointer that is not aligned, for example.
        case $file in
        test/programs/* | */stops_* | */grid_run_*)
            # shellcheck disable=SC2086
            if $EDGE_CC $EDGE_FLAGS -g -fsanitize=undefined,address,float-cast-overflow -fno-sanitize-recover=all \
                "$part/a.c" -o "$part/sanitized" -lm 2> "$part/message"; then
                compared="a sanitized"
            else
                problem="C with sanitizers: $(head -n 1 "$part/message")"
            fi
            ;;
        esac
        for name in official $compared; do
            "$part/$name" > "$part/$name.out" 2> "$part/message"
            echo "exit $?" > "$part/$name.end"
            places "$part/message" >> "$part/$name.end"
        done
        for name in $compared; do
            cmp -s "$part/official.out" "$part/$name.out" || problem="other output ($name)"
            cmp -s "$part/official.end" "$part/$name.end" ||
                problem="$problem end: $(cat "$part/$name.end") official: $(cat "$part/official.end")"
        done
    fi
    rm -rf "${part:?}"
    if [ -n "$problem" ]; then
        # In one piece, since others write their lines at the same time.
        printf '%s\n' "$(echo "DIFFERS $(basename "$file"): $problem" | tr '\n' ' ')"
    elif [ $long = yes ]; then
        echo "both accept it"
    elif [ $got -eq 0 ]; then
        echo "the same run"
    else
        echo "the same errors"
    fi
    exit 0
fi

share=1/1
while [ $# -gt 0 ]; do
    case $1 in
    -s) share=$2; shift ;;
    *) echo "compile_edge.sh: unknown argument $1" >&2; exit 2 ;;
    esac
    shift
done
EDGE_CC=${CC:-clang}
EDGE_FLAGS=$(test/c_flags.sh "$EDGE_CC") || exit 1
EDGE_TEMP=$(mktemp -d) || exit 1
export EDGE_CC EDGE_FLAGS EDGE_TEMP
trap 'rm -rf "${EDGE_TEMP:?}"' EXIT
edge=$EDGE_TEMP/made
mkdir "$edge"

# new <name>: a program of this name, with standard input as its text. A second one with a name would replace the
# first one without a word, so the generators here and in the scripts for the grids note each name that they
# meet again in the file `twice`.
new() {
    if [ -e "$edge/$1.chi" ]; then echo "$1" >> "$edge/twice"; fi
    cat > "$edge/$1.chi"
}
fresh=$(cat test/fresh.awk) || exit 1

# repeat <text> <times>: `\n` in the text is an LF, `#` the number of the time.
repeat() {
    awk -v text="$1" -v times="$2" 'BEGIN {
        # A gsub for each time takes mawk minutes. With "#" for /#/, some awks split at each LF too.
        parts = split(text, part, /#/)
        for (i = 0; i < times; i++) {
            printf "%s", part[1]
            for (k = 2; k <= parts; k++) printf "%s%s", i, part[k]
        }
    }'
}
# body <name>: a file with standard input as the statements of a function.
body() {
    { echo 'fn main() {'; cat; echo '}'; } | new "$1"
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
  echo 'fn main() {'; echo '    print(f2999(0))'; echo '}'; } | new functions
for n in 20 21 22 60000; do
    { echo 'fn main() {'; echo '}'; repeat 'fn f#() {\n    print(x)\n}\n' $n; } | new "errors_$n"
done
{ printf 'fn f('; repeat 'a#: u8, ' 3000; echo ') -> u8 {'; echo '    return a2999'; echo '}'
  echo 'fn main() {'; printf '    print(f('; repeat '7, ' 3000; echo '))'; echo '}'; } | new parameters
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
{ printf 'fn f(a: u8) -> u8 {\nreturn a\n}\nfn main() {\nlet a = '; repeat 'f(' 250; printf 1; repeat ')' 250
  repeat '\nassert(f(1) == f(f(f(1))))' 47000; printf '\n}\n'; } | new long_nested_calls
{ repeat 'fn g#(a: u8) {}\n' 83000; echo 'fn main() {}'; } | new long_functions
{ repeat 'fn g#() {}\n' 124000; echo 'fn main() {}'; } | new long_functions_empty
# The stack budget: how deep the same function can go with other frames (11.3). The count is
# printed before the call that stops.
for frame in '' 'let a: u8 = 1' 'var a = (n + 1) * 2 - n' 'let a = f32(n) * 0.5 < 3.0 and n > 2 or n < -(5)' \
    'for i in 0..1 {\n        var b = i\n        b += -7\n    }'; do
    name=budget_$(printf %s "$frame" | cksum | cut -d ' ' -f 1)
    { printf 'fn f(n: i64) {\n    %b\n' "$frame"; echo '    if n % 100 == 0 {'; echo '        print(n)'; echo '    }'
      echo '    f(n + 1)'; echo '}'; echo 'fn main() {'; echo '    f(0)'; echo '}'; } | new "$name"
done
# Two of them near the end tell the cost to the byte.
for n in 0 1 2 3 4 5 6 7 8 9; do
    { echo 'fn f(n: i64) -> i64 {'; echo '    if n == 0 {'; echo '        return 0'; echo '    }'
      echo '    return 1 + f(n - 1)'; echo '}'; echo 'fn g(n: i64) {'
      repeat '    let a#: u8 = 1\n' "$n"; echo '    print(n)'; echo '    g(n + 1)'; echo '}'
      echo 'fn main() {'; echo '    print(f(200000))'; echo '    g(0)'; echo '}'; } | new "bytes_$n"
done

# Types inside each other, up to the 1,000 of 12.6, and one more; also in the other order.
{ printf 'struct S0 {\n    a: [2]i32\n}\n'
  awk 'BEGIN { for (i = 1; i < 999; i++) printf "struct S%d {\n    a: S%d\n}\n", i, i - 1 }'; } > "$EDGE_TEMP/structs"
{ awk 'BEGIN { for (i = 998; i > 0; i--) printf "struct S%d {\n    a: S%d\n}\n", i, i - 1 }'
  printf 'struct S0 {\n    a: [2]i32\n}\n'; } > "$EDGE_TEMP/structs_reverse"
for order in structs structs_reverse; do
    { cat "$EDGE_TEMP/$order"; printf 'fn f(x: S998) -> S998 {\n    return copy(x)\n}\nfn main() {\n    var x: S998 = zeroed()\n    x'
      repeat .a 999; printf '[1] = 5\n    var y = f(copy(x))\n    y'; repeat .a 999; printf '[0] = 6\n    print(x'
      repeat .a 999; printf '[0])\n    print(y'; repeat .a 999; printf '[1])\n}\n'; } | new "${order}_1000"
done
{ cat "$EDGE_TEMP/structs"; printf 'struct T {\n    a: S998\n}\nfn main() {}\n'; } | new structs_1001
{ cat "$EDGE_TEMP/structs"; printf 'fn f(a: ref [1]S998) {}\nfn main() {}\n'; } | new structs_array_1001
{ awk 'BEGIN { for (i = 0; i < 59999; i++) printf "struct S%d {\n    a: S%d\n}\n", i, i + 1 }'
  printf 'struct S59999 {\n    a: S0\n}\nfn main() {}\n'; } | new structs_cycle
{ echo '    let i = 0'; printf '    var a: '; repeat '[1]' 240; echo 'i32 = zeroed()'
  repeat "    a$(repeat '[i]' 240) += 1\n" 20; printf '    print(a'; repeat '[i]' 240; echo ')'; } | body indexes_240
{ printf '    var a: '; repeat '[2]' 22; echo 'i32 = zeroed()'; printf '    a'; repeat '[1]' 22; echo ' = 5'
  printf '    print(a'; repeat '[1]' 22; echo ')'; } | body array_16m_nested
{ echo '    let v: i32 = 3'; printf '    let a: '; repeat '[1]' 200; printf 'i32 = '; repeat '[' 200; printf v; repeat ']' 200
  printf '\n    print(a'; repeat '[0]' 200; echo ')'; } | body literals_200
{ printf 'let a: '; repeat '[2]' 14; printf 'i32 = '; repeat 'filled(' 14; printf 7; repeat ')' 14
  printf '\nfn main() {\n    print(a'; repeat '[1]' 14; printf ')\n}\n'; } | new constant_nested
# Arrays of 16 MiB, and one byte more; constants of 64 MiB, and one byte more.
printf '%s\n' 'fn sum(b: ref [16777216]u8) -> i64 {' '    var n = 0' '    for i in 0..b.len {' '        n += i64(b[i])' \
    '    }' '    return n' '}' 'fn main() {' '    var a: [16777216]u8 = filled(7)' '    a[16777215] = 9' \
    '    print(sum(a))' '}' | new array_16m
echo '    var a: [16777217]u8 = filled(7)' | body array_16m_wrong
printf '%s\n' 'fn f(x: ref [16777216]u8) -> [16777216]u8 {' '    return copy(x)' '}' 'fn main() {' '    let a = f(zeroed())' \
    '    print(a[3])' '    let b = f(a)' '    print(b[3])' '}' | new array_16m_returned
for more in '' 'let e = true'; do
    printf '%s\n' 'let a: [16777216]u8 = filled(3)' 'let b: [16777216]u8 = copy(a)' 'let c: [16777216]u8 = copy(b)' \
        'let d: [16777216]u8 = zeroed()' "$more" 'fn main() {' '    print(c[16777215])' '    print(d[1])' '}' \
        | new "constants_64m${more:+_wrong}"
done
# Many constants, that need each other in both orders and in a circle.
awk 'BEGIN { print "let c0 = 1"; for (i = 1; i < 100000; i++) printf "let c%d = c%d + 1\n", i, i - 1
    print "fn main() {\n    print(c99999)\n}" }' | new constants_100000
awk 'BEGIN { for (i = 99999; i > 0; i--) printf "let c%d = c%d + 1\n", i, i - 1
    print "let c0 = 1\nfn main() {\n    print(c99999)\n}" }' | new constants_100000_reverse
awk 'BEGIN { for (i = 0; i < 99999; i++) printf "let c%d = c%d + 1\n", i, i + 1
    print "let c99999 = c0 + 1\nfn main() {}" }' | new constants_cycle
# Many fields, elements, types and places.
{ echo 'struct S {'; repeat '    f#: u8\n' 65536; printf '}\nfn main() {\n    var s: S = zeroed()\n    s.f65535 = 4\n    print(s.f65535)\n}\n'
} | new fields_65536
{ echo 'struct S {'; repeat '    f#: u8\n' 20000; printf '}\nfn main() {\n    let v: u8 = 3\n    let s = S{f0: v'
  awk 'BEGIN { for (i = 1; i < 20000; i++) printf ", f%d: v", i }'; printf '}\n    print(s.f19999)\n}\n'; } | new fields_literal
{ printf 'let s: [65536]f64 = ['; repeat '#.5, ' 65535; printf '0.25]\nfn main() {\n    print(s[65534])\n    print(s[65535])\n}\n'
} | new elements_65536
{ printf '    let s: [65537]i32 = ['; repeat '#, ' 65536; echo '0]'; } | body elements_65537
{ echo '    let v = 3'; printf '    let s: [30000]i64 = ['; repeat 'v, ' 29999; echo 'v + 1]'; echo '    print(s[29999])'; } | body elements_values
{ awk 'BEGIN { for (i = 1; i < 30000; i++) printf "fn g%d(a: ref [%d]i32) {}\n", i, i }'; echo 'fn main() {}'; } | new array_types
{ awk 'BEGIN { for (i = 1; i < 4000; i++) printf "let c%d: [%d][1][2][3]u8 = zeroed()\n", i, i }'
  printf 'fn main() {\n    print(c3999[3998][0][1][2])\n}\n'; } | new array_types_nested
{ printf '    print("'; repeat 'a\\n\\u{1F600}?' 100000; echo '")'; } | body string_long
# Close to 1,000,000 tokens, or with many borrows in one call.
{ printf 'fn f(a: mut i32, b: mut i32) {}\nfn main() {\n    var a: i32 = 0\n    var b: i32 = 0\n'
  repeat '    f(mut a, mut b)\n' 110000; echo '}'; } | new long_mut
{ echo 'struct P {'; repeat '    f#: i32\n' 30000; printf '}\nfn f(z: mut i32'; repeat ', a#: mut i32' 30000
  printf ') {}\nfn main() {\n    var p: P = zeroed()\n    var z: i32 = 0\n    f(mut z'; repeat ', mut p.f#' 30000; printf ')\n}\n'
} | new long_mut_fields
sed 's/mut p.f29999)/mut p.f7)/' "$edge/long_mut_fields.chi" | new mut_fields_wrong
{ printf '    let i = 0\n    var a: [1][1][1][1]i64 = zeroed()\n'; repeat '    a[i][i][i][i] = a[i][i][i][i]\n' 37000; } | body long_indexes
{ printf 'struct P {\n    x: i64\n    y: [2]i64\n}\nfn main() {\n    let v = 1\n    var p: P = zeroed()\n'
  repeat '    p = P{x: v, y: [v, v]}\n' 50000; echo '}'; } | new long_structs
{ printf '    var p: [2]i64 = zeroed()\n    var q: [2]i64 = zeroed()\n'; repeat '    p = copy(q)\n    q = filled(1)\n' 71000; } | body long_copies
{ repeat 'let c#: [1][1]f64 = [[-1.0e-300]]\n' 47000; echo 'fn main() {}'; } | new long_constants
{ repeat 'let a#: [1]f64 = filled(0.1)\nlet b#: [2][1]f64 = filled(copy(a#))\n' 28000; echo 'fn main() {}'; } | new long_constants_made
{ echo '    let s = "a"'; repeat '    print(s[0])\n    print("")\n' 83000; } | body long_strings
{ repeat 'struct S# {\n    a: u8\n}\n' 90000; echo 'fn main() {}'; } | new long_struct_types
{ repeat 'type T# = distinct u8\n' 150000; echo 'fn main() {}'; } | new long_distinct_types

# Many cases and arms: each arm calls, and leaves in its own way.
arms() {
    awk -v n="$2" -v shape="$3" 'BEGIN {
        print "union U {"
        for (i = 0; i < n; i++) printf "    C%d%s\n", i, i % 3 ? "(i64)" : ""
        print "}\nfn show(n: i64) {\n    if n % 1000 < 2 {\n        print(n)\n    }\n}"
        print "fn f(u: U, k: i64) -> i64 {\n    var n = 0"
        if (shape == "defer") print "    defer show(k)"
        print "    for n < 3 {\n        n += 1"
        if (shape == "defer") print "        defer show(k + 1000)"
        print "        match u {"
        for (i = 0; i < n; i++) {
            printf "            U.C%d%s {\n                show(%d)\n", i, i % 3 ? "(p)" : "", i
            if (i % 5 == 0) print "                return " i
            if (i % 5 == 1) print "                break"
            if (i % 5 == 2) print "                continue"
            if (i % 5 == 3) print "                n += k"
            print "            }"
        }
        print "        }\n        show(n)\n    }\n    return n\n}\nfn main() {"
        for (i = 0; i < 25; i++) printf "    print(f(U.C%d%s, %d))\n", i, i % 3 ? "(" i ")" : "", i % 3
        printf "    print(f(U.C%d%s, 1))\n}\n", n - 1, (n - 1) % 3 ? "(1)" : ""
    }' | new "$1"
}
arms arms_1000 1000 plain
arms arms_defer_1000 1000 defer
# Many deferred calls, with a way out after each.
{ echo 'fn show(n: i64) {'; echo '    if n % 500 == 0 {'; echo '        print(n)'; echo '    }'; echo '}'
  echo 'fn f(o: Option[i64]) -> Option[i64] {'; echo '    var n = 0'
  repeat '    defer show(#)\n    n += o?\n    if n == # {\n        return Some(n)\n    }\n' 1000
  echo '    return None'; echo '}'; echo 'fn main() {'
  printf '    match f(Some(1)) {\n        Some(x) {\n            print(x)\n        }\n        None {}\n    }\n    match f(None) {\n        Some(x) {}\n        None {}\n    }\n}\n'
} | new defers_1000
{ echo '    let o: Option[i64] = Some(5)'; repeat 'match o {\nNone {}\nSome(p#) {\n' 126; echo 'print(p7)'; repeat '}\n}\n' 126; } | body matches_126
{ printf 'let o: Option[i64] = None\nif false {\n'; repeat '} else if false {\n' 5000; printf '} else if o is None {\nprint(1)\n}\n'; } | body is_after_else_5000
{ printf '    let o: '; repeat 'Option[' 200; printf i32; repeat ']' 200; printf ' = '; repeat 'Some(' 200; printf 7; repeat ')' 200; echo
  printf '    match o {\n        Some(p) {\n            print(1)\n        }\n        None {}\n    }\n'; } | body options_200
{ printf 'union U0 {\n    A([2]i32)\n    B\n}\n'; awk 'BEGIN { for (i = 1; i < 999; i++) printf "union U%d {\n    A(U%d)\n    B\n}\n", i, i - 1 }'; } > "$EDGE_TEMP/unions"
{ cat "$EDGE_TEMP/unions"; printf 'let g: U998 = zeroed()\nfn f(x: U998) -> U998 {\n    return copy(x)\n}\nfn main() {\n    let x: U998 = zeroed()\n    match f(copy(x)) {\n        U998.A(y) {\n            print(1)\n        }\n        U998.B {}\n    }\n    match copy(g) {\n        U998.A(y) {\n            print(1)\n        }\n        U998.B {}\n    }\n}\n'; } | new unions_1000
{ cat "$EDGE_TEMP/unions"; printf 'fn f(x: ref Option[U998]) {}\nfn g(x: ref U998) {\n    let y = Some(copy(x))\n}\nfn main() {}\n'; } | new unions_1001
# The same without a payload in the innermost one.
for n in 1000 1001; do
    awk -v n=$n 'BEGIN { print "union U0 {\n    B\n}"; for (i = 1; i < n; i++) printf "union U%d {\n    A(U%d)\n    B\n}\n", i, i - 1
        print "fn main() {}" }' | new "unions_empty_$n"
done
{ echo 'union U {'; repeat '    C#\n' 65536; printf '}\nfn main() {\n    let u = U.C65535\n    let v = U.C65536\n}\n'; } | new cases_65536_wrong
{ echo 'union U {'; repeat '    C#\n' 65536; printf '}\nfn main() {\n    match U.C65535 {\n'; repeat 'U.C# {}\n' 65535; printf 'U.C65535 {\nprint(1)\n}\n    }\n}\n'; } | new cases_65536
{ echo 'union U {'; repeat '    C#(u8)\n' 65537; printf '}\nfn main() {}\n'; } | new cases_65537
{ printf 'let c: [30000]Option[i32] = ['; repeat 'Some(#), None, ' 14999; printf 'Some(1), Some(77)]\nfn main() {\n    match c[29999] {\n        Some(x) {\n            print(x)\n        }\n        None {}\n    }\n    match c[1] {\n        Some(x) {}\n        None {\n            print(0)\n        }\n    }\n}\n'; } | new constant_options
{ echo '    let v: i64 = 3'; printf '    let c: [2000]Option[i64] = ['; repeat 'Some(v), None, ' 999; printf 'Some(1), checked_add(v, v)]\n    match c[1999] {\n        Some(x) {\n            print(x)\n        }\n        None {}\n    }\n'; } | body options_values
# Close to 1,000,000 tokens
{ echo 'fn f(a: Option[i64]) -> Option[i64] {'; repeat 'let v# = a?\n' 160000; printf 'return None\n}\nfn main() {}\n'; } | new long_try
{ echo 'fn f(a: Result[i64, i64]) -> Result[i64, i64] {'; repeat 'if a? == a? {}\n' 99900; printf 'return Ok(1)\n}\nfn main() {}\n'; } | new long_try_result
{ echo 'fn g() {}'; echo 'fn f() {'; repeat 'defer g()\n' 199990; printf '}\nfn main() {}\n'; } | new long_defer
{ echo 'fn g() {}'; echo 'fn f() {'; repeat 'if true {\ndefer g()\nreturn\n}\n' 83000; printf '}\nfn main() {}\n'; } | new long_defer_blocks
{ echo '    let o: Option[u8] = None'; repeat 'match o {\nNone {}\nSome(p) {}\n}\n' 58000; } | body long_match
{ echo '    let a: u8 = 1'; repeat 'var v#: Option[u8] = checked_mul(a, a)\n' 66000; } | body long_checked
{ echo '    let a: Option[u8] = None'; repeat 'let v# = ok_or(a, 1)\n' 99000; } | body long_ok_or
{ printf 'fn c() -> Result[u8] {\nreturn Ok\n}\nfn f() -> Result[u8] {\n'; repeat 'c()?\n' 199900; printf 'return Ok\n}\nfn main() {}\n'; } | new long_question
{ echo '    var o: Option[u8] = None'; repeat 'if o is Some(p) {\no = None\n}\n' 58000; } | body long_is
{ echo '    let a: u8 = 1'; repeat 'drop checked_mul(a, a)\n' 124000; } | body long_drop
{ echo '    let o: Option[i64] = Some(5)\n    if false {'; repeat '} else if o is None {\n    print(1)\n' 1; echo '}'; } | body is_after_else
{ repeat 'let c#: Result[u8, Option[u8]] = Err(Some(1))\n' 49900; echo 'fn main() {}'; } | new long_constant_results
{ repeat 'union U# {\nA\nB(u8)\n}\n' 70000; echo 'fn main() {}'; } | new long_unions
{ repeat 'fn g#(a: ref Option[[#]u8]) {}\n' 58000; echo 'fn main() {}'; } | new long_option_types

# The small programs, one after the other in one file, and those of several modules.
awk -v folder="$edge" -v first=small_ "$fresh"'
    /^=== / { if (file != "") close(file); file = folder "/" first $2 ".chi"; fresh(file, folder); next }
    file != "" { print > file }' \
    test/small_programs.txt
test/split_modules.sh "$edge" small_ < test/small_modules.txt || exit 1
# The bytes of the frames of arms, payloads and deferred calls.
while IFS='|' read -r name text; do
    for n in 0 1 5; do
        { printf 'union U {\n    A\n    B([3]u8)\n    C(f64)\n}\nfn s(n: i64) {}\nfn t(o: Option[i64], a: [5]u8) {}\nfn t2(o: Option[i64], a: [5]u8) -> [3]u8 {\nreturn filled(1)\n}\n'
          printf 'fn g(n: i64, o: Option[i64]) -> Option[i64] {\n'; repeat 'let a#: u8 = 1\n' "$n"; printf '%b\n' "$text"
          printf 'print(n)\nreturn g(n + 1, o)\n}\nfn main() {\nlet e = g(0, Some(1))\n}\n'; } | new "bytes_${name}_$n"
    done
done << 'END'
match|match Some(n) {\nSome(p) {\nlet z: u8 = 1\n}\nNone {}\n}
two_matches|match o {\nSome(p) {\nlet z: u8 = 1\n}\nNone {}\n}\nmatch o {\nSome(p) {}\nNone {\nlet z = 1\nlet y: u8 = 1\n}\n}
try|let q = (o?) + (checked_add(n, 1)?)
result|let q = ok_or(o, true)
defer|for i in 0..1 {\ndefer t(o, filled(1))\nlet z: u8 = 1\n}
union|let u = U.B(filled(3))\nmatch copy(u) {\nU.A {\ndefer s(1)\n}\nU.B(p) {\nlet a: [3]u8 = copy(p)\n}\nU.C(p) {}\n}
zeroed|let u: Result[U, Option[u8]] = zeroed()
drop|drop t2(o, filled(1))
drop_try|drop checked_add(n, 1)?
is|if o is Some(p) {\nlet z: u8 = 1\n}
is_call|if checked_add(n, 1) is Some(p) {\nlet z = 1\n}\nif checked_add(n, 1) is None {\nlet z = 1\nlet y = 1\n}
is_else|if n < 0 {\nlet z: u8 = 1\n} else if o is Some(p) {\nlet z: u8 = 1\n}
nothing|let u: [3]Result[u8] = [Ok, Ok, Err(1)]
END
# A `?` that leaves no value.
for n in 0 1 5; do
    { printf 'fn c(n: i64, k: [5]u8) -> Result[f64] {\nreturn Ok\n}\n'
      printf 'fn g(n: i64) -> Result[f64] {\n'; repeat 'let a#: u8 = 1\n' "$n"; printf 'c(n, filled(1))?\n'
      printf 'print(n)\nreturn g(n + 1)\n}\nfn main() {\nlet e = g(0)\n}\n'; } | new "bytes_question_$n"
done

# The same for arenas, lists, pools and handles, each below the budget and one byte above it.
{
    printf '%s\n' 'struct T {' '    a: i32' '    b: u8' '}' 'struct W {' '    p: Pool[T]' '    q: Pool[i64]' '    n: i64' '}' \
        'fn fs(a: ref []i64) {}' 'fn fm(a: mut []i64) {}' 'fn fl(a: mut List[i64]) {}' 'fn fp(a: mut Pool[T]) {}' 'fn fw(a: mut W) {}' \
        'fn fa(a: mut Arena) {}' 'fn ft(a: mut T) {}' 'fn fst(a: ref str) {}' 'fn fh(a: Handle[T]) -> Handle[T] {' '    return a' '}'
} > "$EDGE_TEMP/frames"
awk -v before="$EDGE_TEMP/frames" -v folder="$edge" -F '|' "$fresh"'
    BEGIN { while ((getline line < before) > 0) head = head line "\n" }
    /^#/ { next }
    {
        for (more = 0; more < 2; more++) {
            file = folder "/" (more ? "small_" : "long_") "frames_" int(count / 15) ".chi"
            if (count % 15 == 0) { fresh(file, folder); printf "%sfn main() {}\n", head > file }
            left = 67108864 - $1 + more
            printf "fn q%d() {\n", count % 15 > file
            for (i = 0; left > 0; i++) { n = left > 16777216 ? 16777216 : left; printf "var z%d: [%d]u8\n", i, n > file; left -= n }
            text = $2; gsub(/\\n/, "\n", text)
            print "arena m(1000) {\nvar s: []i64 = alloc_zeroed(mut m, 3)\nvar l: List[i64] = alloc_list(mut m, 3)" > file
            print "var p: Pool[T] = alloc_pool(mut m, 3)\nvar w = W{p: alloc_pool(mut m, 3), q: alloc_pool(mut m, 3), n: 1}" > file
            print "var h: Handle[T] = zeroed()\nvar t: T = zeroed()\n" text "\n}\n}" > file
        }
        count++
    }' test/frames.txt
# Close to 1,000,000 tokens again, and long programs that run.
few() { printf 'fn f(a: mut Arena, l: mut List[u8], p: mut Pool[u8], h: Handle[u8]) {\n'; cat; printf '}\nfn main() {}\n'; }
repeat 'append(mut l, 1)\n' 142000 | few | new long_append
repeat 'clear(mut l)\n' 166000 | few | new long_clear
repeat 'let a# = insert(mut p, 1)\n' 99000 | few | new long_insert
repeat 'let a# = set(mut p, h, 1)\n' 83000 | few | new long_set
repeat 'let a# = get(p, h)\n' 110000 | few | new long_get
repeat 'let a# = handle_at(p, 0) == h\n' 90000 | few | new long_handles
repeat 'p.rows[0] = l[0]\n' 80000 | few | new long_rows
repeat 'arena a#(1) {}\n' 125000 | few | new long_arenas
repeat 'if true {\narena b(1) {\nreturn\n}\n}\n' 71000 | few | new long_arenas_left
repeat 'let a#: []u8 = alloc_filled(mut a, 1, 1)\n' 58000 | few | new long_filled
repeat 'let a#: Pool[Pool2] = alloc_pool(mut a, 1)\n' 58000 | sed 's/Pool2/u8/' | few | new long_pools
{ repeat 'fn g#(a: ref []u8) {}\n' 71000; echo 'fn main() {}'; } | new long_slices
{ repeat 'fn g#(a: ref [][#]u8, b: ref Pool[[#]u8]) {}\n' 38000; echo 'fn main() {}'; } | new long_slice_types
{ repeat 'arena a#(#) {\n' 250; echo 'let s: []u8 = alloc_filled(mut a200, 200, 7)'; echo 'print(s[199])'; repeat '}\n' 250; } | body arenas_250
{ printf 'arena a(1000) {\nvar p: Pool[i64] = alloc_pool(mut a, 9)\nlet h = insert(mut p, 5)\nprint(p.rows[0]'
  repeat ' + p.rows[p.rows.len - 1]' 5000; printf ')\n}\n'; } | body rows_chain

# A slot is not used again after its last generation (10.10). This runs for 9 seconds with each compiler.
new slot_retired << 'END'
fn main() {
    arena a(1000) {
        var p: Pool[u8] = alloc_pool(mut a, 2)
        let first = insert(mut p, 1)
        let gone = remove(mut p, first)
        var last = first
        for i in 0..4294967292 {
            last = insert(mut p, 2)
            let more = remove(mut p, last)
        }
        // The slot has the generation 4,294,967,294 now.
        let h = insert(mut p, 3)
        assert(h != last)
        assert(h == handle_at(p, 0))
        match remove(mut p, h) {
            Some(x) {
                print(x)
            }
            None {
                print("none")
            }
        }
        // Retired: the next one is the other slot, and then there is none.
        let k = insert(mut p, 4)
        match get(p, h) {
            Some(x) {
                print(x)
            }
            None {
                print("none")
            }
        }
        match get(p, first) {
            Some(x) {
                print(x)
            }
            None {
                print("none")
            }
        }
        print(p.rows.len)
        let n = insert(mut p, 5)
    }
}
END

# What stops first, and what was done before: each line of test/stops.txt is the body of a program.
cat > "$EDGE_TEMP/stops" << 'END'
struct T {
    a: i32
    b: u8
}
struct W {
    p: Pool[T]
    q: Pool[i64]
    n: i64
}
fn note(x: i64) -> i64 {
    print(x)
    return x
}
fn note_h(x: Handle[i64], n: i64) -> Handle[i64] {
    print(n)
    return x
}
fn stopper(x: i64) -> i64 {
    print("stopper")
    return 1 / x
}
fn show(o: Option[i64]) {
    match o {
        Some(v) {
            print(v)
        }
        None {
            print("none")
        }
    }
}
fn total(s: ref []i64) -> i64 {
    var n = 0
    for i in 0..s.len {
        n = n * 10 + s[i]
    }
    return n
}
fn put_at(s: mut []i64, i: i64, v: i64) {
    s[i] = v
}
fn fill(l: mut List[i64], v: i64) {
    append(mut l, v)
    let last = l[l.len - 1]
    append(mut l, last + 1)
}
fn first_of(s: ref []i64) -> i64 {
    return s[0]
}
fn grow(a: mut Arena, n: i64) -> i64 {
    let s: []i64 = alloc_filled(mut a, n, 5)
    return s.len
}
fn show_all(s: ref []i64) {
    print(total(s))
}
struct Fields {
    small: u8
    list: List[i64]
    marks: []u8
    pool: Pool[i32]
    wide: []i64
}
fn push(f: mut Fields, n: i64) {
    for i in 0..n {
        append(mut f.list, i)
    }
}
fn touch(f: mut Fields, i: i64) {
    f.marks[i] += 1
}
END
awk -v before="$EDGE_TEMP/stops" -v folder="$edge" "$fresh"'
    BEGIN { while ((getline line < before) > 0) head = head line "\n" }
    /^#/ { next }
    { gsub(/\\n/, "\n"); file = folder "/stops_" count++ ".chi"; fresh(file, folder); printf "%sfn main() {\n%s\n}\n", head, $0 > file; close(file) }
' test/stops.txt

test/grids.sh "$edge" || exit 1
test/grids_lost.sh "$edge" || exit 1
test/grids_fields.sh "$edge" || exit 1
test/grids_modules.sh "$edge" || exit 1
test/grids_noalloc.sh "$edge" || exit 1
test/grids_generics.sh "$edge" || exit 1
test/grids_vectors.sh "$edge" || exit 1
test/limits_generics.sh "$edge" || exit 1
test/grids_orders.sh "$edge" || exit 1
# Where the imports of a file end, and errors around that place.
test/heads.sh "$edge" || exit 1

# 1,024 modules with the main one, and one more (12.6, 17.2). Each is the first to import the next one, so the list grows
# while the files are read. The last one is asked for something, so it was really read.
for most in 1023 1024; do
    name=long_modules
    [ $most -eq 1023 ] || name=modules_too_many
    mkdir "$edge/$name"
    awk -v folder="$edge/$name" -v most=$most 'BEGIN {
        printf "import m1\nfn main() {\n    print(m1.f())\n}\n" > (folder "/main.chi")
        for (i = 1; i <= most; i++) {
            file = folder "/m" i ".chi"
            if (i < most) printf "import m%d\npub fn f() -> i64 {\n    return m%d.f()\n}\n", i + 1, i + 1 > file
            else printf "pub fn f() -> i64 {\n    return 7\n}\n" > file
            close(file)
        }
    }' < /dev/null
done
# The same module again and again, in two files. The errors after the 20th are only counted.
mkdir "$edge/imports_repeated"
{ repeat 'import a\n' 160000; printf 'fn main() {\n}\n'; } > "$edge/imports_repeated/main.chi"
repeat 'import b\n' 160000 > "$edge/imports_repeated/a.chi"
printf 'pub fn f() {\n}\n' > "$edge/imports_repeated/b.chi"
# The bytes and the tokens of all files together: at the limit, and one over it. Each file alone is far from it.
for limit in bytes_0 bytes_1 tokens_0 tokens_1; do
    name=long_$limit
    case $limit in *_1) name=too_many_$limit ;; esac
    mkdir "$edge/$name"
    awk -v folder="$edge/$name" -v kind="${limit%_*}" -v more="${limit#*_}" '
        function write(file, text) {
            printf "%s", text > file
            size += length(text)
        }
        function comments(file, bytes) {
            for (; bytes >= 200; bytes -= 100) write(file, sprintf("//%97s\n", ""))
            write(file, sprintf("//%" (bytes - 3) "s\n", ""))
        }
        function sum(file, count) {
            for (; count > 0; count--) write(file, " + 1")
            write(file, "\n}\n")
        }
        BEGIN {
            main = folder "/main.chi"
            other = folder "/a.chi"
            if (kind == "bytes") {
                write(main, "import a\nfn main() {\n}\n")
                comments(main, 2000000)
                comments(other, 4194304 + more - size)
            } else {
                # 13 tokens, 11 tokens, and two for each ` + 1`.
                write(main, "import a\nfn main() {\n    let b = -" (more == 1 ? " -" : "") " 1")
                sum(main, 250000)
                write(other, "pub fn f() -> i64 {\n    return 1")
                sum(other, 249988)
            }
        }' < /dev/null
done
if [ -e "$edge/twice" ]; then
    echo "compile_edge.sh: two programs have the same name:" >&2
    cat "$edge/twice" >&2
    exit 1
fi
find test/programs "$edge" -mindepth 1 -maxdepth 1 \( -name '*.chi' -o -type d \) | sort > "$EDGE_TEMP/all"
test/share.sh "$share" < "$EDGE_TEMP/all" > "$EDGE_TEMP/files" || exit 2
tr '\n' '\0' < "$EDGE_TEMP/files" | xargs -0 -n 1 -P 4 test/compile_edge.sh --part > "$EDGE_TEMP/results"
grep '^DIFFERS' "$EDGE_TEMP/results" | sort
grep -v '^DIFFERS' "$EDGE_TEMP/results" | sort | uniq -c
files=$(wc -l < "$EDGE_TEMP/files")
results=$(wc -l < "$EDGE_TEMP/results")
differ=$(grep -c '^DIFFERS' "$EDGE_TEMP/results")
echo "programs $((files)), results $((results)), differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
