#!/bin/sh
# Checks which functions 11.8 puts into others, and that cc.sh takes the attempt that it asks for. Run it in the sandbox,
# after build.sh. Nothing of this can be seen in what a program writes. For the attempts the costs in the C are made smaller, as
# if the frames were too large.
set -u
cd "$(dirname "$0")/.." || exit 1
temp=$(mktemp -d) || exit 1
trap 'rm -rf "${temp:?}"' EXIT
cat > "$temp/a.chi" << 'END'
fn inner(n: i64) -> i64 {
    var a: [200]i64 = filled(n)
    for i in 1..200 {
        a[i] = a[i - 1] ^ (a[i] + i * n)
    }
    return a[n % 200]
}
fn outer(n: i64, b: ref [300]i64) -> i64 {
    var c: [300]i64 = copy(b)
    c[n] = inner(n)
    return c[n % 300 + 1] + c[n]
}
fn main() {
    print(outer(7, zeroed()))
}
END
"${COMPILE:-out/compile}" "$temp/a.chi" > "$temp/a.c" || exit 1
failed=0

# The names say what has to become of each function: `in_` is put into those that call it, `out_` stays alone. The numbers
# in the names are those of the tokens, with the tokens of the functions that are put into it.
awk '
    function repeat(text, count,    all) { while (count-- > 0) all = all text; return all }
    function make(name, body) { printf "fn %s(n: i64) -> i64 {\n%s\n}\n", name, body }
    function array(size) { return "    var a: [" size "]i64 = filled(n)\n    return a[n]" }
    # These have 13 tokens, 14 and 16, and two more for each ` + 1`.
    function odd(k) { return "    return n" repeat(" + 1", k) }
    function even(k) { return "    return -n" repeat(" + 1", k) }
    function calls(name, k) { return "    return " name "(n)" repeat(" + 1", k) }
    BEGIN {
        make("in_one_place", odd(100))
        make("in_two_places_100", even(43))
        make("out_two_places_101", odd(44))
        make("out_three_places", odd(1))
        make("out_never_called", odd(1))
        make("in_leaf_34", even(10))
        make("in_chain_100", calls("in_leaf_34", 25))
        make("in_leaf_33", odd(10))
        make("out_chain_101", calls("in_leaf_33", 26))
        make("out_calls_itself", "    if n == 0 {\n        return 0\n    }\n" calls("out_calls_itself", 0))
        make("out_circle_1", calls("out_circle_2", 0))
        make("out_circle_2", calls("out_circle_1", 0))
        make("out_calls_circle", calls("out_circle_1", 0))
        # The frame of `main` has about 8,000 bytes, and `out_group` about 800.
        make("out_too_large", array(3000))
        make("in_need_1", array(60))
        make("out_need_2", array(60))
        make("out_group", "    var a: [100]i64 = filled(in_need_1(n))\n    a[1] = out_need_2(n)\n    return a[n]")
        printf "export \"exported_start\"\nexport \"exported_f\" fn out_exported(n: i64) -> i64 {\n%s\n}\n", odd(1)
        print "fn main() {\n    var a: [1000]i64 = zeroed()"
        n = split("in_one_place in_two_places_100 in_two_places_100 out_two_places_101 out_two_places_101 out_three_places out_three_places out_three_places in_chain_100 in_chain_100 out_chain_101 out_chain_101 out_calls_itself out_calls_circle out_too_large out_group out_group out_group out_exported", name, " ")
        for (i = 1; i <= n; i++) printf "    a[%d] = %s(%d)\n", i, name[i], i % 4
        print "    print(a[1])\n}"
    }' < /dev/null > "$temp/rule.chi"
.tools/chidoli check "$temp/rule.chi" || exit 1
"${COMPILE:-out/compile}" --check "$temp/rule.chi" || exit 1
for purpose in "" --library; do
    # shellcheck disable=SC2086
    "${COMPILE:-out/compile}" $purpose "$temp/rule.chi" > "$temp/rule.c" || exit 1
    sed -n 's/^\(.*\)chdu_\([a-z0-9_]*\)(.*\/\* cost .*/\2 \1/p' "$temp/rule.c" | awk -v purpose="$purpose" '
        { inside = / CHD_INSIDE /; wanted = /^in_/; n++ }
        inside != wanted { print "DIFFERS " purpose " " $1 (inside ? " is put into others" : " stays alone"); wrong = 1 }
        END { print "functions " n; exit wrong || n != 19 }
    ' || failed=1
done
# expect <attempt or exit code 3> <name> <cost> [<line>]: the cost of this function is replaced, and for the second
# attempt CHD_INSIDE is the same as for this one.
expect() {
    awk -v name="chdu_$2(" -v cost="$3" -v as="${4:-2}" '
        /^#(el)?if CHD_ATTEMPT == / { attempt = $NF }
        /^#else/ { attempt = 3 }
        /^#define CHD_INSIDE / { inside[attempt] = $0; if (attempt == 2) $0 = inside[as] }
        cost != "" && index($0, name) && /\/\* cost/ { sub(/cost [0-9]+/, "cost " cost) }
        { print }
    ' "$temp/a.c" > "$temp/b.c"
    ./cc.sh --attempt "$temp/attempt" "$temp/b.c" -o "$temp/b" 2> /dev/null
    code=$?
    got=$(head -n 1 "$temp/attempt")
    [ $code -eq 0 ] || got="exit code $code"
    if [ "$got" = "$1" ] && { [ $code -ne 0 ] || [ "$("$temp/b")" = "$("$temp/first")" ]; }; then
        echo "as expected: $1"
    else
        echo "DIFFERS cost ${3:-as it is} of $2: $got, not $1"
        failed=1
    fi
}
./cc.sh "$temp/a.c" -o "$temp/first" || exit 1
expect 1 outer ""
# The frame of `outer` alone has 2,400 bytes, and with `inner` in it 4,000.
expect 2 outer 800
# As if the C compiler put `inner` there without being asked.
expect 3 outer 800 1
# Also without optimization it does not fit.
expect "exit code 3" outer 100
exit $failed
