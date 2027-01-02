#!/bin/sh
# limits_generics.sh <folder>: makes programs for test/compile_edge.sh, just below and just above each limit of 24.6, and
# for the place where the error is (24.6, 24.7). Most are forms of the examples of the specification.
set -eu
folder=$1

awk -v folder="$folder" "$(cat "$(dirname "$0")/fresh.awk")"'
    function begin(name) { begin_file("generic_limit_" name) }
    # The C of these takes a minute to build, so they are only accepted: see compile_edge.sh.
    function begin_long(name) { begin_file("long_generic_limit_" name) }
    function begin_file(name) {
        if (file != "") close(file)
        file = folder "/" name ".chi"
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
    # A declaration with so many fields that a few types of it are close to a limit: `a1: T`, 3 tokens each.
    function wide(n,    i) {
        put("struct G[T] {")
        for (i = 1; i <= n; i++) put("    a" i ": T")
        put("}")
    }
    # The same with cases without a payload, 1 token each, and two with one.
    function cases(n,    i) {
        put("union G[T] {\n    Full(T)\n    Open(Handle[T])")
        for (i = 1; i <= n; i++) put("    C" i)
        put("}")
    }
    # `Option[G[..]]` for each of these types, separated by blanks. Only the sizes need the fields then.
    function options(list,    i, count, parts) {
        count = split(list, parts, " ")
        for (i = 1; i <= count; i++) put("    let " substr("abcdefghijklmnopqrstuvwxyz", i, 1) ": Option[G[" parts[i] "]] = None")
    }
    # A type with n levels of `Handle` around it.
    function handles(type, n) { return repeat("Handle[", n) type repeat("]", n) }
    # `text` so many times, separated by commas. `#` is the number.
    function listed(text, n,    i, j, list, count, parts) {
        count = split(text, parts, /#/)
        for (i = 1; i <= n; i++) {
            list = list (i > 1 ? ", " : "") parts[1]
            for (j = 2; j <= count; j++) list = list i parts[j]
        }
        return list
    }
    # `P` with n type parameters and nothing of them in it, and types that have only such a type as their part.
    function phantom(n) { put("struct P[" listed("A#", n) "] {\n    n: u8\n}") }
    # Programs of the form that gives a table the most rows for a token, one for each table.
    function dense(    i, j, k, n, all, kinds, counts) {
        # A type parameter as a type argument has three edges in the search of 24.2.
        split("12 6 64 64 64", kinds, " "); split("5 15 3 300 7500", counts, " ")
        for (i = 1; i <= 5; i++) {
            begin("dense_edges_" i); phantom(kinds[i]); put("struct S[T] {")
            for (j = 1; j <= counts[i]; j++) put("    f" j ": P[" listed("T", kinds[i]) "]")
            put("}"); end()
        }
        # 65 types for each constant, which no limit counts before phase 7. The types of the text come after them.
        all = listed("T", 64)
        for (i = 1; i <= 2; i++) {
            begin("dense_payloads_" (i == 1 ? "right" : "wrong")); phantom(64); put("union G[T] {\n    Full(P[" all "])\n    Empty\n}")
            for (j = 1; j <= (i == 1 ? 3600 : 46500); j++) put("let c" j ": G[[" j "]u8] = G.Full(zeroed())")
            for (j = 1; j <= (i == 1 ? 1 : 8000); j++) put("fn g" j "(v: [" j "]i8) {\n}")
            end()
        }
        begin("dense_fields_wrong"); phantom(64); put("struct G[T] {\n    a: P[" all "]\n}")
        for (j = 1; j <= 49000; j++) put("let c" j ": G[[" j "]u8] = G{a: zeroed()}")
        end()
        # The same where a literal settles all of them.
        for (i = 1; i <= 2; i++) {
            begin("dense_settled_" (i == 1 ? "right" : "wrong")); phantom(64); n = i == 1 ? 40 : 240
            for (j = 1; j <= n; j++) put("struct S" j "[" listed("A#", 64) "] {\n    a: P[" listed("A#", 64) "]\n}")
            for (j = 1; j <= n; j++) put("let b" j ": P[[" j "]u8, " listed("i8", 63) "] = zeroed()")
            for (j = 1; j <= n; j++) for (k = 1; k <= n; k++) put("let c" j "_" k " = S" k "{a: b" j "}")
            end()
        }
        # In each round of the checks other names are doubtful, so the bodies look into other types.
        begin("dense_rounds"); cases(60000); put("struct D {\n    a: u8\n    a: u8\n}")
        for (i = 1; i <= 3; i++) {
            put("fn f" i "() {")
            for (j = 1; j <= 40; j++) put("    let a" j ": G[[" j "]" (i == 1 ? "D" : i == 2 ? "i8" : "u8") "] = G.C1")
            put("}")
        }
        put("let c: [67108860]u8 = zeroed()"); end()
        # Calls inside each other, each with 64 type parameters that are open.
        begin("dense_open"); phantom(64)
        put("fn f[" listed("A#", 64) "](v: P[" listed("A#", 64) "]) -> P[" listed("A#", 64) "] {\n    return v\n}\nfn main() {")
        put("    let b: P[" listed("[#]u8", 64) "] = P{n: 7}\n    print(" repeat("f(", 250) "b" repeat(")", 250) ".n)\n}")
        # Almost only copies of the shortest function and calls of four tokens.
        for (n = 10; n <= 180; n += 170) {
            if (n == 10) begin("dense_copies"); else begin_long("dense_copies")
            for (i = 1; i <= 300; i++) put("fn g" i "[T](v: ref T) {\n}")
            put("fn all[T](v: ref T) {")
            for (i = 1; i <= 300; i++) put("    g" i "(v)")
            put("}\nfn main() {")
            for (i = 1; i <= n; i++) put("    let a" i ": [" i "]u8 = zeroed()\n    all(a" i ")")
            put("    print(1)\n}")
        }
    }
    # A long type for a parameter: `P` has 60 type arguments, and there are so many groups of it in groups of groups. Each part is
    # another one.
    function long_type(groups,    i, j, text, list, all) {
        for (i = 1; i <= groups; i++) {
            list = ""
            for (j = 1; j <= 60; j++) list = list (j > 1 ? ", " : "") "[" i * 60 + j "]T"
            text = text (text == "" ? "" : ", ") "P[" list "]"
            if (i % 60 == 0) {
                all = all "P[" text "], "
                text = ""
            }
        }
        return "Handle[P[" all "u8" repeat(", u8", 59 - groups / 60) "]]"
    }
    function long_calls(n, text,    i, j, list, type, count, parts) {
        for (i = 1; i <= 60; i++) list = list (i > 1 ? ", " : "") "T" i
        type = long_type(120)
        put("struct P[" list "] {\n    n: u8\n}\nstruct H[T] {\n    a: " type "\n}\nunion U[T] {\n    Full(" type ")\n    Empty\n}")
        put("fn f[T](v: ref " type ") {\n}\nfn second[T](a: ref T, v: ref " type ") {\n}\nfn g[T](a: ref T, v: " type ") {")
        # A gsub for each line takes mawk minutes.
        count = split(text, parts, /#/)
        for (i = 1; i <= n; i++) {
            list = parts[1]
            for (j = 2; j <= count; j++) list = list i parts[j]
            put(list)
        }
        put("}")
        end()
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
        begin_long("calls_again_right"); put(two "\nfn both[T](v: ref T) -> Two[T, T] {\n    return zeroed()\n}\nfn again(b: u8) {")
        put(repeat("    drop both(b)\n", 60000) "}"); end()
        begin("looks_right"); links(31250, ".h"); end()
        begin("looks_wrong"); links(31251, ".h"); end()
        begin("looks_plain_right"); links(62500, ""); end()
        begin("looks_plain_wrong"); links(62501, ""); end()
        begin_long("uses_right"); uses(19996, 1, 2)
        begin("uses_wrong"); uses(19996, 2, 1)
        begin("names_right"); deep_names(9)
        begin("names_wrong"); deep_names(10)
        begin("type_name_right"); long_name(4096, 0)
        begin("type_name_wrong"); long_name(4097, 0)
        begin("call_name_right"); long_name(4093, 1)
        begin("call_name_wrong"); long_name(4094, 1)
        # A string in 1,100 copies: with one in each, the C would have more than 1 GiB.
        begin("strings_right"); long_string(1000000, 1100)
        # The tables for the longest text that 12.6 allows have to be less than 1 GiB (35.6).
        begin("file_right"); put("fn say[T](v: ref T) {\n    print(7)\n}\nfn main() {\n    say(true)\n}")
        put(repeat("// " repeat("a", 96) "\n", 41942))
        begin("parameters_right"); parameters(64)
        begin("parameters_wrong"); parameters(65)
        begin("types_right"); doubled(14); put("struct Un {\n    h: Handle[S0[u8]]\n}"); end()
        # More than half of the limit for the uses, and the same for the types without one.
        begin("types_apart_right"); doubled(14)
        put("fn used[T](v: ref T, h: ref []Handle[S0[u8]]) {\n}\nstruct Un[T] {\n    h: Handle[S0[i8]]\n}\nfn main() {\n    used(true, [])\n}")

        # The same with sizes: those of uses and those of types without one together are more than one limit.
        begin("sizes_apart_right"); wide(30000)
        put("fn unused[T](v: ref T) {"); options("u8 i8 u16 i16 bool [1]u8 [1]i8 [1]u16 [1]i16 [1]bool"); put("}\nfn main() {"); options("u32 i32"); put("    print(7)\n}")
        begin("sizes_apart_wrong"); wide(60000)
        put("fn unused[T](v: ref T) {"); options("u8 i8 u16 i16 bool"); put("}\nfn main() {"); options("u32 i32 u64")
        put("    let x: Option[[200]G[i64]] = None\n}")
        # Almost a limit of cases in each of the three counts.
        begin_long("cases_right"); cases(60000); put("fn looks[T](v: ref T) {")
        for (i = 1; i <= 16; i++) put("    let a" i ": G[" handles("T", i) "] = G.C1")
        put("}\nfn unused[T](v: ref T) {"); options("i8 i16 i32 i64 [1]i8 [1]i16 [1]i32 [1]i64 [2]i8 [2]i16 [2]i32 [2]i64 [3]i8 [3]i16 [3]i32 [3]i64")
        put("}\nfn main() {"); options("u8 u16 u32 u64 [1]u8 [1]u16 [1]u32 [1]u64 [2]u8 [2]u16 [2]u32 [2]u64 [3]u8 [3]u16 [3]u32 [3]u64")
        put("    print(7)\n}")
        # No limit counts what constants look into, before the uses are counted.
        constants = split("G.C1|G.Full(1)|G.Full(true)|G.Open(1)", value, "|")
        for (j = 1; j <= constants; j++) {
            begin("constants_" j); cases(60000)
            for (i = 1; i <= 150; i++) put("let c" i ": G[" (j == 1 ? handles("u8", i) : "u8") "] = " (j == 1 || i == 150 ? value[j] : "G.C2"))
            end()
            begin("constants_many_" j); cases(60000)
            for (i = 1; i <= 150; i++) put("let c" i ": G[" handles("u8", i) "] = G.C2")
            put("let last: G[u8] = " value[j]); end()
        }
        begin("constants_full"); cases(60000)
        for (i = 1; i <= 150; i++) put("let c" i ": G[[" i "]u8] = G.Full(zeroed())")
        end()
        dense()
        # Long types of parameters, which are not looked through again for each call.
        begin("long_call"); long_calls(100000, "f(v)")
        begin("long_second"); long_calls(80000, "second(a, v)")
        begin("long_wrong"); long_calls(100000, "f(a)")
        begin("long_struct"); long_calls(40000, "let x# = H{a: v}")
        begin("long_case"); long_calls(35000, "let x#: U[T] = U.Full(v)")
        begin("long_open_case"); long_calls(40000, "let x# = U.Full(v)")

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
