#!/bin/sh
# Checks that cc.sh takes the attempt that 11.8 asks for. Run it in the sandbox, after build.sh. The costs in the C are
# made smaller here, as if the frames were too large.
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
