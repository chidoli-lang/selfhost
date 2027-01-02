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

# The names say what has to become of each function: `in_` is put into those that call it, `out_` stays alone. In the C
# `1__` stands for `in_module__`. The numbers
# in the names are those of the tokens, with the tokens of the functions that are put into it.
#
# The order of the choice is that of the names in C, `in_module__need` for a function of a module. The files and the
# functions are in the other order, and only the first one fits into a group.
# The uses of generic functions have the same names, behind a number.
#
# An array of k numbers adds 16 k to the cost of a function, each ` + 1` adds 16, and a call 24. The costs below were read in the C.
# Each function `out_g_*` is too long to be put into `main`.
mkdir "$temp/rule"
awk -v module="$temp/rule/in_module.chi" '
    function repeat(text, count,    all) { while (count-- > 0) all = all text; return all }
    function make(name, body) { printf "fn %s(n: i64) -> i64 {\n%s\n}\n", name, body; made++ }
    function generic(name, body, uses) { printf "fn %s[T](v: ref T, n: i64) -> i64 {\n%s\n}\n", name, body; made += uses }
    # The mark before a function is a token too.
    function marked(name, body) { print "@noalloc"; make(name, body) }
    function array(size) { return "    var a: [" size "]i64 = filled(n)\n    return a[n]" }
    # These have 13 tokens, 14 and 16, and two more for each ` + 1`.
    function odd(k) { return "    return n" repeat(" + 1", k) }
    function even(k) { return "    return -n" repeat(" + 1", k) }
    function calls(name, k) { return "    return " name "(n)" repeat(" + 1", k) }
    # A caller with an array and these calls.
    function caller(name, size, added) { make("out_g_" name, array(size) repeat(" + 1", 45) added); callers[++many] = "out_g_" name }
    BEGIN {
        print "import in_module"
        make("in_one_place", odd(100))
        make("in_two_places_100", even(43))
        make("out_two_places_101", odd(44))
        marked("in_marked_100", odd(43))
        marked("out_marked_101", even(43))
        make("in_three_places", odd(1))
        make("out_never_called", odd(1))
        make("in_leaf_34", even(10))
        make("in_chain_100", calls("in_leaf_34", 25))
        make("in_leaf_33", odd(10))
        make("out_chain_101", calls("in_leaf_33", 26))
        make("out_calls_itself", "    if n == 0 {\n        return 0\n    }\n" calls("out_calls_itself", 0))
        make("out_circle_1", calls("out_circle_2", 0))
        make("out_circle_2", calls("out_circle_1", 0))
        make("out_calls_circle", calls("out_circle_1", 0))

        # In two places of a caller, which has a cost of 1720 or 16 less. A small function adds its cost less 256, here 1720.
        make("in_twice_fits", array(105)); caller("twice_fits", 41, " + in_twice_fits(1) + in_twice_fits(2)")
        make("out_twice_large", array(105)); caller("twice_large", 40, " + out_twice_large(1) + out_twice_large(2)")
        # In one place of a caller with 1056, which has room for 3168 more. The first two have more than 100 tokens and
        # add 3160 and 3176, and the small ones, with a cost of 256 more, too.
        make("in_once_fits", array(135) repeat(" + 1", 44)); caller("once_fits", 1, " + in_once_fits(1)")
        make("out_once_large", array(136) repeat(" + 1", 44)); caller("once_large", 1, " + out_once_large(1)")
        make("in_once_small_fits", array(195)); caller("once_small_fits", 1, " + in_once_small_fits(1)")
        make("out_once_small_large", array(196)); caller("once_small_large", 1, " + out_once_small_large(1)")
        # In one place of each of two callers, and there is no room in one of them for a function in two places.
        make("out_two_callers", array(105))
        caller("two_callers_1", 400, " + out_two_callers(1)")
        caller("two_callers_2", 1, " + out_two_callers(1)")

        # At most 4,000 tokens of small functions come to one caller. Those of a large one do not count.
        make("in_tokens_100", even(43)); caller("tokens_4000", 100, repeat(" + in_tokens_100(1)", 40))
        make("out_tokens_100", even(43)); caller("tokens_4100", 100, repeat(" + out_tokens_100(1)", 41))
        make("in_tokens_full", even(43)); make("out_tokens_more", odd(0))
        caller("tokens_4013", 100, repeat(" + in_tokens_full(1)", 40) " + out_tokens_more(1)")
        make("in_tokens_part", even(43)); make("in_tokens_part_50", even(18)); make("out_tokens_rest_51", odd(19))
        caller("tokens_4001", 100, repeat(" + in_tokens_part(1)", 39) " + in_tokens_part_50(1) + out_tokens_rest_51(1)")
        # Before the small ones and after them.
        make("in_tokens_a_large", odd(50)); make("in_tokens_b_100", even(43)); make("in_tokens_c_large", odd(50))
        caller("tokens_large", 100, " + in_tokens_a_large(1)" repeat(" + in_tokens_b_100(1)", 40) " + in_tokens_c_large(1)")

        # These callers have 1080, so room for 3240 more, and each of the two functions adds 1960.
        make("in_need_1", array(120))
        make("out_need_2", array(120))
        caller("need", 1, " + in_need_1(n) + out_need_2(n)")
        make("out_order_z", array(120))
        make("in_order_a", array(120))
        caller("order", 1, " + out_order_z(n) + in_order_a(n)")
        make("out_other_module", array(120))
        printf "pub fn need(n: i64) -> i64 {\n%s\n}\n", array(120) > module
        caller("module", 1, " + out_other_module(n) + in_module.need(n)")
        printf "export \"exported_start\"\nexport \"exported_f\" fn out_exported(n: i64) -> i64 {\n%s\n}\n", odd(1)

        # Each use of a generic function is a function (24.9). The same call in two of them is one call in the program.
        make("out_from_two_uses", odd(1)); make("in_from_one_use", odd(1)); make("in_twice_in_one_use", odd(1))
        generic("out_g_two_uses", array(1) repeat(" + 1", 45) " + out_from_two_uses(1)", 2)
        generic("out_g_one_use", array(1) repeat(" + 1", 45) " + in_from_one_use(1) + in_twice_in_one_use(1) + in_twice_in_one_use(2)", 1)
        generic("in_small_use", odd(1), 2)
        generic("out_never_used", odd(1), 0)
        print "fn main() {\n    var a: [1000]i64 = zeroed()"
        for (i = 0; i < 2; i++) {
            printf "    a[0] = out_g_two_uses(true, 1) + out_g_two_uses(2, 1) + out_g_one_use(2, 1)\n"
            printf "    a[0] += in_small_use(true, 1) + in_small_use(2, 1)\n"
        }
        n = split("in_one_place in_two_places_100 in_two_places_100 out_two_places_101 out_two_places_101 in_marked_100 in_marked_100 out_marked_101 out_marked_101 in_three_places in_three_places in_three_places in_chain_100 in_chain_100 out_chain_101 out_chain_101 out_calls_itself out_calls_circle out_exported", name, " ")
        for (i = 1; i <= many; i++) { name[++n] = callers[i]; name[++n] = callers[i] }
        for (i = 1; i <= n; i++) printf "    a[%d] = %s(%d)\n", i, name[i], i % 4
        print "    print(a[1])\n}"
        # With those of the module, the exported one and `main`.
        print made + 3 > (module ".count")
    }' < /dev/null > "$temp/rule/main.chi"
.tools/chidoli check "$temp/rule/main.chi" || exit 1
"${COMPILE:-out/compile}" --check "$temp/rule/main.chi" || exit 1
count=$(cat "$temp/rule/in_module.chi.count")
for purpose in "" --library; do
    # shellcheck disable=SC2086
    "${COMPILE:-out/compile}" $purpose "$temp/rule/main.chi" > "$temp/rule.c" || exit 1
    sed -n -e 's/^\(.*\)chdu_\([a-z0-9_]*\)(.*\/\* cost .*/\2 \1/p' -e 's/^\(.*\)chdg_[0-9]*_\([a-z0-9_]*\)(.*\/\* cost .*/\2 \1/p' "$temp/rule.c" | awk -v purpose="$purpose" -v count="$count" '
        { inside = / CHD_INSIDE /; wanted = /^(in|1_)_/; n++ }
        inside != wanted { print "DIFFERS " purpose " " $1 (inside ? " is put into others" : " stays alone"); wrong = 1 }
        END { print "functions " n; exit wrong || n != count }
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
# An exported function that only gives a number keeps its frame, so the first attempt is right.
cat > "$temp/number.chi" << 'END'
export "number_start"
export "number_seven" fn seven() -> i64 {
    return 7
}
fn inner(n: i64) -> i64 {
    return n + 1
}
export "number_next" fn next(n: i64) -> i64 {
    let twice = n * 2
    return inner(twice) * 3 - twice
}
END
"${COMPILE:-out/compile}" --library "$temp/number.chi" > "$temp/number.c" || exit 1
./cc.sh --library --attempt "$temp/attempt" "$temp/number.c" -o "$temp/number.o"
if [ "$(head -n 1 "$temp/attempt")" = 1 ]; then echo "as expected: exports"; else
    echo "DIFFERS exports: $(cat "$temp/attempt")"
    failed=1
fi
expect 1 outer ""
# The frame of `outer` alone has 2,400 bytes, and with `inner` in it 4,000.
expect 2 outer 800
# As if the C compiler put `inner` there without being asked.
expect 3 outer 800 1
# Also without optimization it does not fit.
expect "exit code 3" outer 100

# refused <what> <text> <name of a program> <option> <cc> <flags>: cc.sh has to give 3, this text and no result.
refused() {
    rm -f "$temp/b"
    # shellcheck disable=SC2086
    CC=$5 CC_FLAGS=$6 ./cc.sh $4 "$temp/$3" -o "$temp/b" 2> "$temp/message"
    code=$?
    if [ $code -eq 3 ] && [ ! -e "$temp/b" ] && grep -q "$2" "$temp/message"; then
        echo "as expected: refused $1"
    else
        echo "DIFFERS $1: exit code $code: $(head -n 1 "$temp/message")"
        failed=1
    fi
}
# A C compiler that gives no reports, and ones that only say that all went well.
"${COMPILE:-out/compile}" --library "$temp/rule/main.chi" > "$temp/library.c" || exit 1
cc=${CC:-clang}
flags=$(test/c_flags.sh "$cc") || exit 1
for option in "" --library; do
    from=a.c
    [ -z "$option" ] || from=library.c
    refused "no reports $option" "no report" $from "$option" "$cc" "$(echo "$flags" | sed 's/-fstack-usage//')"
    refused "no object file $option" "no object file" $from "$option" true "$flags"
done
printf '#!/bin/sh\ncase " $* " in *" -c "*) exec "%s" "$@" ;; esac\n' "$cc" > "$temp/no_link"
chmod +x "$temp/no_link"
refused "no program" "not linked" a.c "" "$temp/no_link" "$flags"
# One that leaves out the report of a function.
cat > "$temp/one_less" << 'END'
#!/bin/sh
"$REAL_CC" "$@" || exit 1
while [ $# -gt 1 ]; do
    [ "$1" != -o ] || reports=${2%.o}.su
    shift
done
case $reports in *.su) [ ! -e "$reports" ] || { grep -v chdu_outer "$reports" > "$reports.new"; mv "$reports.new" "$reports"; } ;; esac
END
chmod +x "$temp/one_less"
REAL_CC=$cc
export REAL_CC
refused "a function without a report" "fails chdu_outer" a.c "" "$temp/one_less" "$flags"

# What stands beside the functions of the program (35.10). Each line is a frame, and the last one says what is wrong.
# frames <inside> <wanted> <name>=<size>...
frames() {
    inside=$1
    wanted=$2
    shift 2
    for frame; do printf 'a.c:1:%s\t%s\tstatic\n' "${frame%=*}" "${frame#*=}"; done > "$temp/a.su"
    got=$(awk -v "inside=$inside" -f frames.awk "$temp/few.c" "$temp/a.su" | grep -v '^frame' | sort | tr '\n' ';')
    if [ "$got" = "$wanted" ]; then
        echo "as expected: frames ${wanted:-pass}"
    else
        echo "DIFFERS frames $*: $got, not $wanted"
        failed=1
    fi
}
cat > "$temp/few.c" << 'END'
int32_t chd_export_3(void) CHD_SYMBOL("lib_f");
int32_t chd_start(void *memory) CHD_SYMBOL("lib_start");
CHD_FUNCTION i64 chdu_f(void) { /* cost 100 */
CHD_INSIDE i64 chdu_g(void) { /* cost 100 */
END
frames 1 "" chdu_f=384
frames 0 "fails chdu_g;" chdu_f=384
frames 0 "" _chdu_f=384 chdu_g=384
frames 1 "fails chdu_f;" chdu_f=385
frames 1 "fails chdu_f;" chdu_f=180 chdu_f.cold=189
frames 1 "fails chdu_f;" chdu_f.cold=16
frames 1 "" chdu_f=0 _lib_f=8000 chd_body_3=8352 chd_body_4=8352
frames 1 "wrong export 3 16385 16384;" chdu_f=0 _lib_f=8000 chd_body_3=8353
frames 1 "wrong export 3 16385 16384;" chdu_f=0 chd_export_3.part.0=8000 chd_body_3=8353
frames 1 "" chdu_f=0 lib_start=8000 chd_start_with=8352 chd_constants=32752
frames 1 "wrong start 16385 16384;" chdu_f=0 lib_start=8000 chd_start_with=8353
frames 1 "wrong constants 49153 49152;" chdu_f=0 lib_start=8000 chd_start_with=8352 chd_constants=32753
frames 1 "wrong runtime 16385 16384;" chdu_f=0 chd_put=8000 chd_stop=8353
frames 1 "$(printf 'wrong a.c:1:other\t16\tstatic;')" chdu_f=0 other=16
exit $failed
