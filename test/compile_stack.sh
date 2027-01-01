#!/bin/sh
# Checks that the budget of 64 MiB always ends before the real stack does (11.4, 11.8). Run it in
# the sandbox, after build.sh.
#
#   --cc <cc>   another C compiler, or one with options, such as "clang -arch x86_64"
# COMPILE is another compiler to test than out/compile.
#
#   -s <k>/<n>  only one of n shares (test/share.sh)
#   --no-run    only the reports, for a C compiler that builds for another machine
#
# The C compiler reports the real frame of every function (-fstack-usage). For a function of the
# program, the sum of its reports, each with 16 bytes more, may be four times its cost (11.8). The
# cost stands in the C at each call. The programs are the ones that test/compile.txt and
# test/programs have, and programs made here: many values that are needed at the same time, of each
# type, and arrays, structs and strings, in functions that call themselves, that call each other in
# a circle, and that a small recursive function calls in one place, so that a C compiler would like
# to put them into it, and large payloads, arms, ways out and deferred calls. These also run until their budget ends, which must be
# R0401 and not a crash. Programs with exports (35) are looked at as libraries too: there the functions that C calls and
# the runtime have 16 KiB together.
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL

if [ "${1:-}" = --part ]; then
    # Some programs: a line for each function with a frame, `<sum> <4 x cost> <name> <file>`,
    # and a line `program` or `DIFFERS` for each file.
    shift
    part=$(mktemp -d "$STACK_TEMP/part.XXXXXX") || exit 1
    for file; do
        purpose=
        [ ! -d "$file" ] || file=$file/main.chi
        case $file in library:*) file=${file#library:}; purpose=--library ;; esac
        # shellcheck disable=SC2086
        if ! "${COMPILE:-out/compile}" $purpose "$file" > "$part/a.c" 2> "$part/message"; then
            # A test with errors. What is made here has none.
            case $file in
            "$STACK_TEMP"/*) echo "DIFFERS $file: $(head -n 1 "$part/a.c")" ;;
            *) echo "none $file" ;;
            esac
            continue
        fi
        rm -f "$part/a.su"
        # shellcheck disable=SC2086
        if ! $STACK_CC $STACK_FLAGS -c "$part/a.c" -o "$part/a.o" 2> "$part/message"; then
            echo "DIFFERS $file: C: $(head -n 1 "$part/message")"
            continue
        fi
        awk -v file="$file" '
            # A function without a report is not in the program: nothing calls it, or it does nothing.
            FILENAME == ARGV[1] {
                # The cost of an exported function stands where its body is started.
                if (/^static .* chd_body_/) inside = 1
                if (inside && match($0, /chdu_[A-Za-z0-9_]+\(/)) { body = substr($0, RSTART, RLENGTH - 1); inside = 0 }
                if (match($0, /chd_run\(chd_body_[0-9]+, &c, [0-9]+/)) {
                    n = substr($0, RSTART, RLENGTH); sub(/^.* /, "", n); cost[body] = n
                }
                if ($1 == "#define" && $2 == "CHD_MAIN_COST") cost["chdu_main"] = $3
                if (match($0, /chd_enter\([0-9]+/)) {
                    n = substr($0, RSTART + 10, RLENGTH - 10)
                    match($0, /chdu_[A-Za-z0-9_]+\(/)
                    cost[substr($0, RSTART, RLENGTH - 1)] = n
                }
                next
            }
            {
                n = split($0, field, "\t")
                name = field[1]
                sub(/^.*:/, "", name)
                sub(/[ (].*$/, "", name)
                # A copy or a piece that the C compiler made has more after a point.
                sub(/\..*$/, "", name)
                sub(/^_/, "", name)
                if (field[3] !~ /^(static|dynamic,bounded)$/) print "DIFFERS " file ": " $0
                if (name !~ /^chdu_/) { if (name !~ /^chd_|^main$/ && field[2] > 16384) print "DIFFERS " file ": " $0; next }
                if (!(name in cost)) { print "DIFFERS " file ": no cost for " name; next }
                sum[name] += field[2] + 16
            }
            END {
                for (name in sum) {
                    print "frame", sum[name], 4 * cost[name], name, file
                    if (sum[name] > 4 * cost[name]) print "DIFFERS " file ": " name " uses " sum[name] " bytes, its cost is " cost[name]
                }
            }
        ' "$part/a.c" "$part/a.su"
        case $file in
        "$STACK_TEMP"/*)
            # shellcheck disable=SC2086
            if [ "$STACK_RUN" = yes ]; then
                $STACK_CC $STACK_FLAGS "$part/a.c" -o "$part/a" -lm 2> "$part/message"
                "$part/a" > /dev/null 2> "$part/message"
                got=$?
                [ $got -eq 101 ] && grep -q '^stop\[R0401\]' "$part/message" ||
                    echo "DIFFERS $file: exit code $got: $(head -n 1 "$part/message")"
            fi ;;
        esac
        echo "program $file"
    done
    exit 0
fi

STACK_CC=${CC:-clang}
STACK_RUN=yes
share=1/1
while [ $# -gt 0 ]; do
    case $1 in
    --cc) STACK_CC=$2; shift ;;
    -s) share=$2; shift ;;
    --no-run) STACK_RUN=no ;;
    *) echo "compile_stack.sh: unknown argument $1" >&2; exit 2 ;;
    esac
    shift
done
STACK_TEMP=$(mktemp -d) || exit 1
STACK_FLAGS=$(test/c_flags.sh "$STACK_CC") || exit 1
export STACK_CC STACK_RUN STACK_FLAGS STACK_TEMP
trap 'rm -rf "${STACK_TEMP:?}"' EXIT
mkdir "$STACK_TEMP/made"

# made <type> <values> <shape>: `large` keeps this many values until its end.
#   self:   large calls itself, with all values needed after the call
#   circle: large, middle and small call each other
#   once:   small calls itself, and large in one place, which returns before the next round
made() {
    awk -v type="$1" -v count="$2" -v shape="$3" 'BEGIN {
        if (type == "bool") { first = "n % 3 == 0"; zero = "false" }
        else if (type ~ /^f/) { first = type "(n % 100)"; zero = "0.0" }
        else if (type == "i64") { first = "n % 100"; zero = "0" }
        else { first = type "(n % 100)"; zero = "0" }
        print "fn large(n: i64) -> " type " {"
        print "    let a0 = " first
        for (i = 1; i < count; i++) {
            if (type == "bool") print "    let a" i " = a" i - 1 " != (n % " i + 2 " == 1)"
            else if (type ~ /^f/) print "    let a" i " = a" i - 1 " * 0.5 + " i ".25"
            else print "    let a" i " = wrapping_add(wrapping_mul(a" i - 1 ", 7), " i % 100 ")"
        }
        # Nothing before this can be computed again later without all the others.
        if (shape == "self") print "    var sum = large(n + 1)"
        else if (shape == "circle") print "    var sum = middle(n + 1)"
        else print "    var sum = a" int(count / 2)
        for (i = 0; i < count; i++) {
            if (type == "bool") print "    sum = sum != (a" i " and n % " i + 3 " != 2)"
            else if (type ~ /^f/) print "    sum = sum * a" i " + 1.5"
            else print "    sum = wrapping_mul(sum, 31) ^ a" i
        }
        print "    return sum\n}"
        if (shape == "circle") {
            print "fn middle(n: i64) -> " type " {\n    return small(n + 1, " zero ")\n}"
            print "fn small(n: i64, last: " type ") -> " type " {\n    let x = large(n)\n    return select(n > 5, x, last)\n}"
        }
        if (shape == "once") {
            print "fn small(n: i64) -> i64 {"
            print "    if large(n) == " zero " {\n        print(n)\n    }"
            print "    return small(n + 1) + 1\n}"
            print "fn main() {\n    print(small(0))\n}"
        } else print "fn main() {\n    print(large(0))\n}"
    }' > "$STACK_TEMP/made/$3_$1_$2.chi"
}
for type in bool i8 i16 i32 i64 u8 u16 u32 u64 f32 f64; do
    for count in 10 100 400; do
        for shape in self circle once; do made $type $count $shape; done
    done
done
# Many parameters, which are in the frame of the caller, at several calls.
for type in u8 i64; do
    awk -v type=$type 'BEGIN {
        printf "fn many(n: i64"
        for (i = 0; i < 200; i++) printf ", a%d: %s", i, type
        print ") -> i64 {\n    if a7 == 9 {\n        return 1\n    }"
        for (k = 0; k < 3; k++) {
            printf "    let b%d = many(n + 1", k
            for (i = 0; i < 200; i++) printf ", a%d", (i + k) % 200
            print ")"
        }
        print "    return b0 + b1 + b2\n}\nfn main() {"
        printf "    print(many(0"
        for (i = 0; i < 200; i++) printf ", %d", (i == 7) ? 1 : i % 9 % 8
        print "))\n}"
    }' > "$STACK_TEMP/made/many_$type.chi"
done

# whole <element> <length> <shape>: arrays, and structs with one, in a function that calls itself.
#   value:   as parameter, as result, copied, and made at once for a call
#   borrow:  `ref` and `mut`, with a new array in each round
#   parts:   an array and a struct are built from parts, and a part of a result is read
#   strings: strings are passed on
whole() {
    awk -v type="$1" -v length_="$2" -v shape="$3" 'BEGIN {
        array = "[" length_ "]" type
        one = "1"
        if (type ~ /^f/) one = "1.5"
        if (type == "bool") one = "true"
        print "struct Whole {\n    rows: " array "\n    last: " type "\n}"
        if (shape == "value") {
            print "fn large(n: i64, a: " array ", w: Whole) -> " array " {"
            print "    let b = large(n + 1, copy(w.rows), Whole{rows: copy(a), last: a[n % " length_ "]})"
            print "    var c = large(n + 2, filled(b[0]), copy(w))"
            print "    c[0] = b[n % " length_ "]"
            print "    return copy(c)\n}"
            print "fn main() {\n    let a = large(0, filled(" one "), zeroed())\n}"
        } else if (shape == "borrow") {
            print "fn large(n: i64, a: mut " array ", w: ref Whole, last: ref " type ") -> i64 {"
            print "    var b = copy(w.rows)"
            print "    b[n % " length_ "] = a[0]"
            print "    let v = Whole{rows: copy(b), last: last}"
            print "    let x = large(n + 1, mut b, v, a[0])"
            print "    let y = large(n + 1, mut a, w, v.rows[0])"
            print "    a[0] = b[0]"
            print "    let z = passed(mut w.others, mut w.rows, w.n, b)"
            print "    return x + y + z\n}"
            print "fn passed(p: mut Pool[" array "], q: mut Pool[Row], n: i64, s: ref []" type ") -> i64 {"
            print "    let h = handle_at(q, n)\n    let k = insert(mut q, Row{a: filled(s[0]), h: h})"
            print "    let c = copy(p.rows[0])\n    let d = copy(q.rows[n].a)"
            print "    let x = passed(mut p, mut q, n + 1, c)\n    let y = passed(mut p, mut q, n + 2, d)\n    return x + y\n}"
            print "fn main() {\n    var a: " array " = filled(" one ")"
            print "    print(large(0, mut a, zeroed(), " one "))\n}"
        } else if (shape == "parts") {
            print "fn large(n: i64) -> Whole {"
            print "    let many: [3]" array " = [large(n + 1).rows, large(n + 2).rows, zeroed()]"
            print "    let part = large(n + 3).rows[n % " length_ "]"
            print "    return Whole{rows: copy(many[n % 3]), last: part}\n}"
            print "fn main() {\n    let a = large(0)\n}"
        } else {
            print "fn large(n: i64, s: ref str, t: ref str) -> i64 {"
            print "    let u = \"abc\""
            print "    return large(n + 1, t, s) + large(n + 2, u, \"d\") + i64(s[n % 3]) + t.len\n}"
            print "fn main() {\n    print(large(0, \"abc\", \"def\"))\n}"
        }
    }' > "$STACK_TEMP/made/$3_$1_$2.chi"
}
for type in bool u8 i32 f64; do
    for length in 1 3 100 5000 200000; do
        for shape in value borrow parts; do whole $type $length $shape; done
    done
done
whole u8 1 strings

# choose <element> <length> <shape>: large payloads, arms and deferred calls in functions that call
# themselves.
#   arms:    a union is a parameter and a result, and each arm needs its payload after a call
#   ways:    `?`, `ok_or` and results, with a way out after each
#   defer:   deferred calls with large values, which are made at the end
#   scalars: many payloads that are needed at the same time, and the checked_ functions
choose() {
    awk -v type="$1" -v length_="$2" -v shape="$3" 'BEGIN {
        array = "[" length_ "]" type
        one = "1"
        if (type ~ /^f/) one = "1.5"
        if (type == "bool") one = "true"
        print "union Shape {\n    All(" array ")\n    One(" type ")\n    Two(Option[" array "])\n    Empty\n}"
        if (shape == "arms") {
            print "fn large(n: i64, s: Shape) -> Shape {"
            print "    match large(n + 1, Shape.Two(Some(filled(" one ")))) {"
            print "        Shape.All(a) {\n            let b = large(n + 2, Shape.All(copy(a)))"
            print "            match copy(b) {\n                Shape.All(c) {\n                    return Shape.One(c[n % " length_ "])\n                }"
            print "                Shape.One(c) {\n                    return Shape.Two(Some(copy(a)))\n                }"
            print "                Shape.Two(c) {\n                    return Shape.Two(copy(c))\n                }"
            print "                Shape.Empty {}\n            }\n            return Shape.All(copy(a))\n        }"
            print "        Shape.One(a) {\n            return large(n + 3, Shape.One(a))\n        }"
            print "        Shape.Two(a) {\n            match copy(a) {\n                Some(b) {\n                    return large(n + 4, Shape.All(copy(b)))\n                }"
            print "                None {}\n            }\n        }\n        Shape.Empty {\n            return copy(s)\n        }\n    }"
            print "    return Shape.Empty\n}\nfn main() {\n    let a = large(0, Shape.Empty)\n}"
        } else if (shape == "ways") {
            print "fn large(n: i64, o: Option[" array "]) -> Result[" array ", i64] {"
            print "    let a = ok_or(copy(o), n)?"
            print "    let b = large(n + 1, Some(copy(a)))?"
            print "    let c = ok_or(small(n + 1, Ok(copy(b))), 7)?"
            print "    let d = [(large(n + 2, Some(copy(c)))?)[0], b[0], (large(n + 3, None)?)[n % " length_ "]]"
            print "    return Ok(filled(d[n % 3]))\n}"
            print "fn small(n: i64, r: Result[" array ", i64]) -> Option[" array "] {"
            print "    match large(n + 1, None) {\n        Ok(a) {\n            return Some(copy(a))\n        }"
            print "        Err(e) {\n            return Some(small(e, copy(r))?)\n        }\n    }\n}"
            print "fn main() {\n    let a = large(0, Some(filled(" one ")))\n}"
        } else if (shape == "defer") {
            print "fn keep(a: " array ", s: Shape, n: i64) {}"
            print "fn change(a: mut " array ", n: i64) {\n    a[n % " length_ "] = " one "\n}"
            print "fn large(n: i64, a: " array ") -> Option[" array "] {"
            print "    var b = copy(a)"
            print "    defer again(n + 1, Shape.All(copy(b)))"
            print "    defer change(mut b, n)"
            print "    for i in 0..2 {\n        defer keep(copy(b), Shape.Two(Some(copy(a))), i)"
            print "        let c = large(n + 1, copy(b))?"
            print "        if n % 3 == i {\n            return Some(copy(c))\n        }"
            print "        defer again(n + 2, Shape.All(copy(c)))"
            print "        if n % 5 == i {\n            break\n        }\n    }"
            print "    return large(n + 3, copy(b))\n}"
            print "fn again(n: i64, s: Shape) {\n    defer again(n + 1, copy(s))\n    match copy(s) {\n        Shape.All(a) {\n            match large(n + 1, copy(a)) {\n                Some(b) {\n                    again(n + 1, Shape.All(copy(b)))\n                }\n                None {}\n            }\n        }"
            print "        Shape.One(a) {}\n        Shape.Two(a) {}\n        Shape.Empty {}\n    }\n}"
            print "fn main() {\n    again(0, Shape.All(filled(" one ")))\n}"
        }
    }' > "$STACK_TEMP/made/$3_$1_$2.chi"
}
for type in bool u8 i32 f64; do
    for length in 1 3 100 5000 200000; do
        for shape in arms ways defer; do choose $type $length $shape; done
    done
done
# Many payloads that are all needed at the same time, and the calls that give an `Option`.
for type in u8 i32 i64; do
    awk -v type=$type 'BEGIN {
        of = type == "i64" ? "" : type
        wide = type == "i64" ? "p" : "i64(p)"
        print "fn large(n: i64, o: Option[" type "]) -> Option[" type "] {"
        print "    defer show(large(n + 7, o), n)"
        for (i = 0; i < 60; i++) {
            printf "    let a%d = checked_add(%s, %s)?\n", i, i ? "a" i - 1 : of "(n % 9)", of "(n % " i + 1 ")"
            printf "    let b%d = checked_mul(a%d, %d)\n", i, i, i % 2
            printf "    match b%d {\n        Some(p) {\n            show(large(n + " wide ", o), n)\n        }\n        None {\n            return None\n        }\n    }\n", i
        }
        print "    var sum = large(n + 1, b0)?"
        for (i = 0; i < 60; i++) print "    sum = wrapping_mul(sum, 31) ^ a" i "\n    sum = sum ^ (b" i "?)"
        print "    return Some(sum)\n}\nfn show(o: Option[" type "], n: i64) {}"
        print "fn main() {\n    let a = large(0, None)\n}"
    }' > "$STACK_TEMP/made/scalars_$type.chi"
done

# stored <element> <length> <shape>: large elements in arenas, in functions that call themselves.
#   pools:   `insert`, `set`, `remove`, `get` with large results that are needed after a call
#   lists:   lists and slices of large elements, read and written
#   arenas:  an arena in each round, with several ways out
#   borrow:  slices, lists, pools, strings and pool structs passed on, and literals made for a slice
stored() {
    awk -v type="$1" -v length_="$2" -v shape="$3" 'BEGIN {
        array = "[" length_ "]" type
        one = "1"
        if (type ~ /^f/) one = "1.5"
        if (type == "bool") one = "true"
        print "struct Row {\n    a: " array "\n    h: Handle[Row]\n}"
        print "struct World {\n    rows: Pool[Row]\n    others: Pool[" array "]\n    n: i64\n}"
        if (shape == "pools") {
            print "fn large(n: i64, w: mut World, h: Handle[Row]) -> Option[Row] {"
            print "    let k = insert(mut w.rows, Row{a: filled(" one "), h: h})"
            print "    let old = set(mut w.rows, k, Row{a: filled(" one "), h: k})"
            print "    let gone = remove(mut w.rows, k)"
            print "    let found = get(w.rows, k)"
            print "    let first = large(n + 1, mut w, k)?"
            print "    match copy(old) {\n        Some(x) {\n            let c = large(n + 2, mut w, x.h)?"
            print "            let last = insert(mut w.others, copy(x.a))"
            print "            match remove(mut w.others, last) {\n                Some(y) {\n                    return Some(Row{a: copy(y), h: c.h})\n                }\n                None {}\n            }\n        }\n        None {}\n    }"
            print "    match copy(gone) {\n        Some(x) {\n            return Some(copy(x))\n        }\n        None {}\n    }"
            print "    if n == 7 {\n        return copy(found)\n    }\n    return Some(copy(first))\n}"
        } else if (shape == "lists") {
            print "fn large(n: i64, l: mut List[" array "], s: mut [][3]" array ", b: ref " array ") -> " array " {"
            print "    let i = n % l.len"
            print "    let a = copy(l[i])"
            print "    let e = large(n + 1, mut l, mut s, a)\n    append(mut l, copy(e))"
            print "    s[i][n % 3] = copy(l[l.len - 1])"
            print "    let c = copy(s[i])"
            print "    let part = copy(s[i][1])\n    let d = large(n + 2, mut l, mut s, part)"
            print "    l[i] = copy(c[n % 3])"
            print "    if n % 2 == 0 {\n        clear(mut l)\n        append(mut l, copy(a))\n    }"
            print "    return copy(d)\n}"
        } else if (shape == "lost") {
            print "fn large(n: i64, b: ref " array ") -> Result[" array "] {"
            print "    if n % 2 == 0 {\n        drop half(n + 1, b)?\n    }"
            print "    let o: Option[" array "] = Some(copy(b))\n    drop part(n, b)"
            print "    if copy(o) is Some(x) {\n        large(n + 1, x)?\n        if part(n, x) is None {\n            return Ok\n        }\n    }"
            print "    if part(n + 2, b) is Some(y) {\n        large(n + 1, y)?\n        if copy(o) is None {\n            return Err(copy(y))\n        }\n    }"
            print "    large(n + 2, b)?\n    return Ok\n}"
            print "fn half(n: i64, b: ref " array ") -> Result[" array ", " array "] {\n    large(n + 1, b)?\n    return Ok(copy(b))\n}"
            print "fn part(n: i64, b: ref " array ") -> Option[" array "] {\n    return Some(copy(b))\n}"
        } else if (shape == "arenas") {
            print "fn large(n: i64, b: ref " array ") -> Option[" array "] {"
            print "    arena a(n % 3) {"
            print "        let s: []u8 = alloc_filled(mut a, n % 3, 7)"
            print "        let x = large(n + 1, b)?"
            print "        arena c(1) {\n            let t: []u8 = alloc_zeroed(mut c, 1)"
            print "            if t[0] == 1 {\n                return Some(copy(x))\n            }"
            print "            for i in 0..2 {\n                arena d(0) {\n                    let y = large(n + 1, x)?\n                    if i == n % 2 {\n                        break\n                    }\n                    return Some(copy(y))\n                }\n            }\n        }"
            print "        if s.len == 5 {\n            return None\n        }\n    }"
            print "    return large(n + 3, b)\n}"
        } else {
            print "fn large(n: i64, s: ref []" type ", p: mut Pool[" array "], w: mut World, t: ref str, a: mut Arena) -> i64 {"
            print "    var b: " array " = filled(" one ")"
            print "    b[n % " length_ "] = s[0]"
            print "    let made = copy_string(mut a, [])\n    let x = large(n + 1, b, mut p, mut w, made, mut a)"
            print "    let y = large(n + 1, [" one ", b[0], s[0]], mut p, mut w, t, mut a)"
            print "    let z = passed(mut w.others, mut w.rows, w.n, b)"
            print "    return x + y + z\n}"
            print "fn passed(p: mut Pool[" array "], q: mut Pool[Row], n: i64, s: ref []" type ") -> i64 {"
            print "    let h = handle_at(q, n)\n    let k = insert(mut q, Row{a: filled(s[0]), h: h})"
            print "    let c = copy(p.rows[0])\n    let d = copy(q.rows[n].a)"
            print "    let x = passed(mut p, mut q, n + 1, c)\n    let y = passed(mut p, mut q, n + 2, d)\n    return x + y\n}"
        }
        print "fn main() {\n    arena a(500000000) {"
        print "        var w = World{rows: alloc_pool(mut a, 9), others: alloc_pool(mut a, 9), n: 0}"
        if (shape == "pools") print "        let x = large(0, mut w, zeroed())"
        else if (shape == "lists") {
            print "        var l: List[" array "] = alloc_list(mut a, 9)\n        append(mut l, filled(" one "))"
            print "        var s: [][3]" array " = alloc_zeroed(mut a, 9)\n        let x = large(0, mut l, mut s, filled(" one "))"
        } else if (shape == "arenas" || shape == "lost") print "        let x = large(0, filled(" one "))"
        else {
            print "        var p: Pool[" array "] = alloc_pool(mut a, 9)\n        let h = insert(mut p, filled(" one "))"
            print "        let x = large(0, [" one "], mut p, mut w, \"t\", mut a)"
        }
        print "    }\n}"
    }' > "$STACK_TEMP/made/$3_$1_$2.chi"
}
for type in bool u8 i32 f64; do
    for length in 1 3 100 5000 200000; do
        for shape in pools lists arenas borrow lost; do stored $type $length $shape; done
    done
done
# Many handles, lengths and rows that are all needed at the same time.
awk 'BEGIN {
    print "fn large(n: i64, p: mut Pool[i64], q: mut Pool[Handle[i64]], l: mut List[u8]) -> i64 {"
    for (i = 0; i < 80; i++) {
        printf "    let a%d = handle_at(p, (n + %d) %% p.rows.len)\n    let b%d = p.rows[(p.rows.len + n) %% (l.len + %d)] + i64(l[n %% l.len])\n", i, i, i, i + 1
        printf "    let c%d = get(q, handle_at(q, 0))\n", i
    }
    print "    var sum = large(n + 1, mut p, mut q, mut l)"
    for (i = 0; i < 80; i++) printf "    if a%d == q.rows[0] {\n        sum += b%d\n    }\n    match c%d {\n        Some(x) {\n            if x == a%d {\n                sum += 1\n            }\n        }\n        None {}\n    }\n", i, i, i, i
    print "    return sum\n}\nfn main() {\n    arena a(100000) {\n        var p: Pool[i64] = alloc_pool(mut a, 900)\n        var q: Pool[Handle[i64]] = alloc_pool(mut a, 9)"
    print "        var l: List[u8] = alloc_list(mut a, 90)\n        append(mut l, 0)\n        for i in 0..900 {\n            let h = insert(mut p, i)\n        }\n        let h = insert(mut q, handle_at(p, 8))"
    print "        print(large(0, mut p, mut q, mut l))\n    }\n}"
}' > "$STACK_TEMP/made/handles.chi"

{ cat test/compile.txt
  while read -r file; do
      main=$file
      [ ! -d "$file" ] || main=$file/main.chi
      if grep -q '^export "' "$main"; then echo "library:$main"; fi
  done < test/compile.txt
  for file in test/libraries/*.chi test/libraries/*/main.chi; do echo "library:$file"; done
  find test/programs "$STACK_TEMP/made" -name '*.chi'; } | sort > "$STACK_TEMP/all"
test/share.sh "$share" < "$STACK_TEMP/all" > "$STACK_TEMP/files" || exit 2
tr '\n' '\0' < "$STACK_TEMP/files" | xargs -0 -n 10 -P 4 test/compile_stack.sh --part > "$STACK_TEMP/results"
grep '^DIFFERS' "$STACK_TEMP/results" | sort
files=$(wc -l < "$STACK_TEMP/files")
done=$(grep -c '^program' "$STACK_TEMP/results")
none=$(grep -c '^none' "$STACK_TEMP/results")
differ=$(grep -c '^DIFFERS' "$STACK_TEMP/results")
awk '$1 == "frame" { n++; if ($2 / $3 > most) { most = $2 / $3; line = $4 " in " $5 } }
    END { printf "functions with a frame %d, the largest part of four times the cost: %.2f, %s\n", n, most, line }' \
    "$STACK_TEMP/results" | sed "s|$STACK_TEMP/||"
echo "files $((files)), programs $done, with errors $none, differ $differ"
frames=$(grep -c '^frame' "$STACK_TEMP/results")
[ "$differ" -eq 0 ] && [ "$frames" -gt 0 ] && [ $((done + none)) -eq "$files" ]
