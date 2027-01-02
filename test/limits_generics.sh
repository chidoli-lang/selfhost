#!/bin/sh
# limits_generics.sh <folder>: makes programs for test/compile_edge.sh, just below and just above each limit of 24.6, and
# for the place where the error is (24.6, 24.7). Most are forms of the examples of the specification.
set -eu
folder=$1

awk -v folder="$folder" "$(cat "$(dirname "$0")/fresh.awk")"'
    function begin(name) {
        if (file != "") close(file)
        file = folder "/generic_limit_" name ".chi"
        fresh(file, folder)
        printf "" > file
    }
    function put(text) { print text > file }
    function end() { put("fn main() {}") }
    function repeat(text, n,    half) {
        if (n == 0) return ""
        half = repeat(text, int(n / 2))
        return half half (n % 2 ? text : "")
    }

    # Lists that calls settle: each line has a new one, of 18 tokens.
    function chain(n,    i) {
        put(two "\nfn both[T](v: ref T) -> Two[T, T] {\n    return zeroed()\n}\nfn chain[T](a0: ref T) {")
        for (i = 1; i <= n; i++) put("    let a" i " = both(a" i - 1 ")")
        put("}")
    }
    # The same, and what looks into a struct, 16 tokens each.
    function links(n, field,    i) {
        put("struct Link[T] {\n    h: Handle[[2]T]\n}\nfn wrap[T](v: ref T) -> Link[T] {\n    return zeroed()\n}")
        put("fn links[T](a0: ref Link[T]) {")
        for (i = 1; i <= n; i++) put("    let a" i " = wrap(a" i - 1 field ")")
        put("}")
    }
    # Types that lead to two others each.
    function doubled(n,    i) {
        for (i = 0; i < n; i++) put("union S" i "[T] {\n    A(S" i + 1 "[[1]T])\n    B(S" i + 1 "[[0]T])\n}")
        put("struct S" n "[T] {\n    n: u8\n}")
    }
    # A function with ten uses, and one with a single use: together 999,970 tokens and those of the second, with 19,996 lines.
    function uses(n, fives, fours,    i, kinds, kind, count) {
        put("fn big[T](v: ref T) {\n    var x = 1")
        for (i = 0; i < n; i++) put("    x = x + 1")
        put("}\nfn small[T](v: ref T) {\n    var x = 1")
        put(repeat("    x = x + 1\n", fives) repeat("    x = -x\n", fours) "}\nfn main() {\n    small(true)")
        count = split("i8 i16 i32 i64 u8 u16 u32 u64 f32 f64", kinds, " ")
        for (i = 1; i <= count; i++) put("    let a" i ": " kinds[i] " = 1" (i > 8 ? ".0" : "") "\n    big(a" i ")")
        put("}")
    }
    function deep_names(n,    i) {
        put(two)
        for (i = 1; i < n; i++) put("fn f" i "[T](v: ref T) {\n    let next: Two[T, T] = Two{n: 0}\n    f" i + 1 "(next)\n}")
        put("fn f" n "[T](v: ref T) {\n}\nfn main() {\n    let b: u8 = 1\n    f1(b)\n}")
    }
    # A type that is written with this number of bytes, as the type of a field or of a value that is given to a function
    # with a name of one letter.
    function long_name(bytes, called,    i, parameters, arguments, rest) {
        for (i = 1; i <= 17; i++) parameters = parameters (i > 1 ? ", " : "") "T" i
        arguments = repeat("N" repeat("a", 249) ", ", 16)
        rest = bytes - 3 - 32 - 4000
        put("struct N" repeat("a", 249) " {\n    n: u8\n}\nstruct M" repeat("b", rest - 1) " {\n    n: u8\n}")
        put("struct W[" parameters "] {\n    n: u8\n}")
        if (called) put("fn k[T](v: ref T) {\n}")
        put("fn g(h: " (called ? "ref " : "Handle[") "W[" arguments "M" repeat("b", rest - 1) "]" (called ? "" : "]") ") {")
        if (called) put("    k(h)")
        put("}")
        end()
    }
    function long_string(bytes, copies,    i) {
        put("fn say[T](v: ref T, n: i64) {\n    if n > 0 {\n        print(\"" repeat("a", bytes) "\")\n    }\n}\nfn main() {")
        for (i = 1; i <= copies; i++) put("    let a" i ": [" i "]u8 = zeroed()\n    say(a" i ", 0)")
        put("}")
    }
    function parameters(n,    i, list) {
        for (i = 1; i <= n; i++) list = list (i > 1 ? ", " : "") "T" i
        put("struct P[" list "] {\n    a: u8\n}")
        end()
    }
    # Each place that counts, after a chain that leaves 28 tokens and a function with a head of 12 or of 14. What it looks into has 16.
    function look(name, head, text, n) {
        begin(name)
        chain(n)
        put("struct S[T] {\n    a: T\n    b: T\n    c: T\n}\nunion U[T] {\n    A(T)\n    B(T)\n    Z\n}")
        put("union V {\n    Full(u8)\n    Empty\n}")
        put("fn pad[T](v: ref " (head == 14 ? "[]" : "") "T) {\n}\nfn before(v: ref [2]u8) {\n    pad(v)\n}")
        gsub(/\\n/, "\n", text)
        put(text)
        end()
    }
    BEGIN {
        two = "struct Two[A, B] {\n    n: u8\n}"
        begin("calls_right"); chain(55555); end()
        begin("calls_wrong"); chain(55556); end()
        # After the limit the types of calls are unknown, and other errors are still there.
        begin("calls_then_wrong"); chain(55556)
        put("fn last(b: u8) {\n    let y: i32 = both(b)\n}\nfn other(b: u8) {\n    let y: i32 = b\n}"); end()
        # The same list again counts once.
        begin("calls_again_right"); put(two "\nfn both[T](v: ref T) -> Two[T, T] {\n    return zeroed()\n}\nfn again(b: u8) {")
        put(repeat("    drop both(b)\n", 60000) "}"); end()
        begin("looks_right"); links(31250, ".h"); end()
        begin("looks_wrong"); links(31251, ".h"); end()
        begin("looks_plain_right"); links(62500, ""); end()
        begin("looks_plain_wrong"); links(62501, ""); end()
        begin("uses_right"); uses(19996, 1, 2)
        begin("uses_wrong"); uses(19996, 2, 1)
        begin("names_right"); deep_names(9)
        begin("names_wrong"); deep_names(10)
        begin("type_name_right"); long_name(4096, 0)
        begin("type_name_wrong"); long_name(4097, 0)
        begin("call_name_right"); long_name(4093, 1)
        begin("call_name_wrong"); long_name(4094, 1)
        # A string in 1,100 copies: with one in each, the C would have more than 1 GiB.
        begin("strings_right"); long_string(1000000, 1100)
        begin("parameters_right"); parameters(64)
        begin("parameters_wrong"); parameters(65)
        begin("types_right"); doubled(14); put("struct Un {\n    h: Handle[S0[u8]]\n}"); end()
        # More than half of the limit for the uses, and the same for the types without one.
        begin("types_apart_right"); doubled(14)
        put("fn used[T](v: ref T, h: ref []Handle[S0[u8]]) {\n}\nstruct Un[T] {\n    h: Handle[S0[i8]]\n}\nfn main() {\n    used(true, [])\n}")

        # The place of the error, in a declaration without uses or outside of generic ones.
        # Some awks also split at the ends of lines, so these are written as two characters.
        places = split("struct Un {\\n    h: Handle[S0[u8]]\\n}|" \
            "struct Un[T] {\\n    h: Handle[S0[u8]]\\n}|" \
            "struct Un[T] {\\n    h: Handle[Two[T, S0[u8]]]\\n}|" \
            "struct Un[T] {\\n    h: Handle[Two[i8, S0[u8]]]\\n}|" \
            "struct Un[T] {\\n    h: Handle[Two[Handle[S0[u8]], i8]]\\n}|" \
            "fn un[T](v: ref T, h: ref []Handle[S0[u8]]) {\\n}|" \
            "fn un[T](v: ref T, h: ref [2]Option[Handle[S0[u8]]]) {\\n}|" \
            "fn un[T](v: ref T) -> Result[Handle[S0[u8]], i32] {\\n    for {}\\n}|" \
            "fn give[A](v: ref A) -> Option[Handle[S0[A]]] {\\n    return None\\n}\\nfn un[T](v: ref T, i: u8) {\\n    let o = give(i)\\n}|" \
            "fn give[A](v: ref A) -> Option[Handle[S0[A]]] {\\n    return None\\n}\\nfn un[T](v: ref T, i: u8) {\\n    let o = give(v)\\n}|" \
            "struct Box[A] {\\n    h: Option[Handle[S0[u8]]]\\n}\\nfn un[T](v: ref T) {\\n    let b: Box[T] = Box{h: None}\\n}|" \
            "struct Box[A] {\\n    h: Option[Handle[S0[A]]]\\n}\\nfn un[T](v: ref T) {\\n    let b: Box[u8] = Box{h: None}\\n}|" \
            "fn a[T](v: ref T, h: Handle[S0[u8]]) {\\n}\\nfn b(h: Handle[S0[u8]]) {\\n}|" \
            "fn b(h: Handle[S0[u8]]) {\\n}\\nfn a[T](v: ref T, h: Handle[S0[u8]]) {\\n}", place, "|")
        for (i = 1; i <= places; i++) { begin("place_" i); put(two); doubled(16); gsub(/\\n/, "\n", place[i]); put(place[i]); end() }
        # The names of the patterns, the results and what is expected of parts are unknown after the limit. Before it they are not,
        # so each of these programs has an error of its own then.
        looks = split("fn f(s: ref S[u8]) {\\n    let y: bool = s.b\\n}|" \
            "fn f() {\\n    let s = S{a: 1, b: 2, c: 3}\\n    let y: bool = s\\n}|" \
            "fn f() {\\n    let s: S[u8] = S{a: 1, b: 2, c: true}\\n}|" \
            "fn f() {\\n    let u = U.A(1)\\n    let y: bool = u\\n}|" \
            "fn f() {\\n    let u: U[u8] = U.A(true)\\n}|" \
            "fn f() {\\n    let u: U[u8] = U.Z\\n    let y: bool = u\\n}|" \
            "fn f(u: U[u8]) {\\n    match u {\\n        U.A(v) {\\n            let y: bool = v\\n        }\\n        U.B(w) {\\n        }\\n        U.Z {\\n        }\\n    }\\n}|" \
            "fn f(u: U[u8]) {\\n    match u {\\n        U.A(v) {\\n        }\\n    }\\n}|" \
            "fn f(u: U[u8]) {\\n    match u {\\n        U.A {\\n        }\\n        U.B(w) {\\n        }\\n        U.Z {\\n        }\\n    }\\n}|" \
            "fn f(s: ref S[u8]) {\\n    let y: bool = s.d\\n}|" \
            "fn f() {\\n    let s = S{a: zork, b: 2, c: 3}\\n}\\nfn g() {\\n    let s = S{a: zork, b: 2, c: 3}\\n}|" \
            "let d: S[i32] = S{a: 1, b: 2, c: 3}\\nfn f(s: ref S[u8]) {\\n}|" \
            "fn f(v: V) {\\n    match v {\\n        V.Full(n) {\\n            let y: bool = n\\n        }\\n        V.Empty {\\n        }\\n    }\\n}", text, "|")
        for (i = 1; i <= looks; i++) {
            look("look_" i "_right", 12, text[i], 55554)
            look("look_" i "_wrong", 14, text[i], 55554)
            look("look_" i "_after", 12, text[i], 55556)
        }
        # Outside of the limit: two lists in two functions, and the expected types of arguments.
        look("expected_after", 12, "fn two[A](a: ref A, b: u8) -> A {\\n    return copy(a)\\n}\\nfn f() {\\n    let y: bool = two(1, true)\\n}\\nfn g() {\\n    let y: bool = two(1, zork)\\n}", 55556)
        look("expected_before", 12, "fn two[A](a: ref A, b: u8) -> A {\\n    return copy(a)\\n}\\nfn f() {\\n    let y: bool = two(1, true)\\n}", 1)
    }'
