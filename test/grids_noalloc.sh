#!/bin/sh
# Makes programs about the mark `@noalloc` (29) for test/compile_edge.sh in the folder that is given.
#
#   noalloc_<seed>        random programs of three modules: up to 60 functions that call each other in chains and circles, from
#                         every place where a call can stand, some with the mark and some exported. Some of them take memory,
#                         in each of the ways there are, some have other errors of phase 6 before or after that, and in some
#                         programs there are errors of phase 5. More than 20 errors are wanted here
#   grid_noalloc_*        each thing that takes memory, directly or behind one or two calls, in each kind of statement
#   noalloc_chain_*       a chain and a circle of 50,000 functions
#
# The number of random programs and the first seed can be given too, and that one of how many has exports, 4 if it is not given.
set -eu
LC_ALL=C
export LC_ALL
folder=$1
count=${2:-150}
seed=${3:-1}
apart=${4:-4}

awk -v folder="$folder" -v count="$count" -v seed="$seed" -v apart="$apart" '
function one_of(n) { return int(rand() * n) }
function chance(p) { return rand() < p }
function line(text,   i, s) { for (i = 0; i < level; i++) s = s "    "; body = body s text "\n" }
function fresh_name() { return "v" ++names }
# The name of a function of this kind, seen from the module here, or "".
function callee(kind,   tries, k) {
    for (tries = 0; tries < 8; tries++) {
        k = one_of(functions)
        if (kinds[k] == kind && home[k] >= module && !(opens[k])) return (home[k] == module ? "" : letter[home[k]] ".") kind "_" k
    }
    return ""
}
function expression(depth,   c, f) {
    c = one_of(depth <= 0 ? 3 : 10)
    if (c == 0) return one_of(5)
    if (c == 1) return "n"
    if (c == 2) return "x"
    if (c == 3) return "(" expression(depth - 1) ")"
    if (c == 4) return expression(depth - 1) " - " expression(0)
    if (c == 5) return "select(" expression(depth - 1) " > 1, " expression(depth - 1) ", 2)"
    if (c == 6) return "i64(i32(" expression(depth - 1) "))"
    if (c == 7 && arena != "" && (!used || chance(0.03))) {
        used = 1
        f = callee("f")
        if (f != "") return f "(mut " arena ", n - 1, " expression(depth - 1) ")"
    }
    f = callee("g")
    return f == "" ? "3" : f "(n - 1, " expression(depth - 1) ")"
}
function source(   c, v) {
    v = fresh_name()
    c = one_of(arena == "" ? 1 : 8)
    if (c == 0) {
        line("arena " v "(4096) {"); level++
        line("let w" v ": []u8 = alloc_zeroed(mut " v ", 2)")
        level--; line("}")
    }
    if (c == 1) line("let " v ": []i64 = alloc_zeroed(mut " arena ", 2)")
    if (c == 2) line("let " v " = alloc_filled(mut " arena ", 2, " expression(0) ")")
    if (c == 3) { line("var " v ": List[i64] = alloc_list(mut " arena ", 2)"); line("append(mut " v ", " expression(1) ")") }
    if (c == 4) { line("var " v ": Pool[i64] = alloc_pool(mut " arena ", 2)"); line("drop insert(mut " v ", 1)") }
    if (c == 5) line("print(copy_string(mut " arena ", [97, 98]))")
    if (c == 6) line("drop copy_string(mut " arena ", [97, 98])")
    if (c == 7) line("let " v " = Box{p: alloc_pool(mut " arena ", 1)}")
}
# An error of phase 6, or something right that is close to one.
function trouble(   c, v) {
    c = one_of(8)
    v = fresh_name()
    if (c == 0) { line("var " v ": i64"); line("print(" v ")") }
    if (c == 1) line("break")
    if (c == 2) { line("let " v ": i64"); line(v " = 1"); line(v " = " expression(1)) }
    if (c == 3) { line(kind == "p" ? "return" : kind == "q" ? "return None" : "return n"); line("print(" expression(1) ")") }
    if (c == 4) { line("var " v ": [2]i64"); line(v "[0] = " expression(1)) }
    if (c == 5) { line("var " v " = 1"); line("both(mut " v ", " v ", " expression(1) ")") }
    if (c == 6) { line("var " v ": i64"); line(v " = " expression(1)); line("print(" v ")") }
    if (c == 7) { line("for {"); level++; line("break"); level--; line("}") }
}
function statement(depth,   c, v, f, outer) {
    used = 0
    if (chance(sources)) { source(); return }
    if (chance(troubles)) { trouble(); return }
    c = one_of(depth <= 0 ? 8 : 16)
    v = fresh_name()
    if (c == 0) line("let " v " = " expression(2))
    if (c == 1) line("t += " expression(2))
    if (c == 2) line("print(" expression(2) ")")
    if (c == 3) line("assert(" expression(2) " != 77 or " expression(1) " == 2)")
    if (c == 4 && (f = callee("p")) != "" && arena != "") line((chance(0.5) ? "defer " : "") f "(mut " arena ", n - 1, " expression(1) ")")
    if (c == 5 && (f = callee("g")) != "") line("drop " f "(n - 1, " expression(1) ")")
    if (c == 6) { line("var " v " = [" expression(1) ", " expression(1) "]"); line(v "[" expression(1) "] = " expression(2)) }
    if (c == 7) line("let " v " = Cell{v: " expression(2) "}.v")
    if (c == 8 || c == 9) {
        line("if " expression(2) " > 1 {"); block(depth - 1)
        if (chance(0.5)) { line("} else if " expression(2) " > 0 {"); block(depth - 1) }
        if (chance(0.5)) { line("} else {"); block(depth - 1) }
        line("}")
    }
    if (c == 10) { line("for " v " in " expression(1) ".." expression(1) " {"); block(depth - 1); line("}") }
    if (c == 11) { line("for t < " expression(1) " {"); level++; line("t += 5"); level--; block(depth - 1); line("}") }
    if (c == 12 && (f = callee("q")) != "") {
        line("match " f "(n - 1, " expression(1) ") {"); level++
        line("Some(" v ") {"); block(depth - 1); line("}")
        line("None {"); block(depth - 1); line("}")
        level--; line("}")
    }
    if (c == 13 && (f = callee("q")) != "") { line("if " f "(n - 1, " expression(1) ") is Some(" v ") {"); block(depth - 1); line("}") }
    if (c == 14 && kind == "q" && (f = callee("q")) != "") line("let " v " = " f "(n - 1, " expression(1) ")?")
    if (c == 15 && chance(sources * 3)) {
        outer = arena; arena = v
        line("arena " v "(" (chance(0.5) ? 4096 : 512 " + n") ") {"); block(depth - 1); line("}")
        arena = outer
    }
}
function block(depth,   i, most) {
    level++
    most = one_of(3)
    for (i = 0; i <= most; i++) statement(depth)
    level--
}
function write_function(k,   head, mark, i) {
    kind = kinds[k]; module = home[k]
    arena = kind == "f" || kind == "p" ? "a" : ""
    mark = chance(marks) ? "@noalloc" (chance(0.1) ? " // here" : "") "\n" (chance(0.1) ? "\n// and here\n" : "") : ""
    head = mark (module > 0 || chance(0.2) ? "pub " : "")
    if (exported && module == 0 && kind == "g" && chance(0.5)) head = head "export \"s_" k "\" "
    head = head "fn " kind "_" k "(" (arena != "" ? "a: mut Arena, " : "") "n: i64, x: i64)"
    head = head (kind == "p" ? "" : kind == "q" ? " -> Option[i64]" : " -> i64") " {\n"
    body = ""; level = 1; names = 0
    line("if n <= 0 {"); level++; line(kind == "p" ? "return" : kind == "q" ? "return " (k % 2 ? "None" : "Some(x)") : "return x"); level--; line("}")
    line("var t = 1")
    for (i = one_of(4); i >= 0; i--) statement(2)
    if (wrong && chance(0.15)) line("print(zork" k ")")
    used = 0
    if (kind == "q") line("return Some(t + " expression(1) ")")
    else if (kind != "p" && (troubles == 0 || chance(0.95))) line("return t + " expression(1))
    text[module] = text[module] head body "}\n\n"
}
# An exported function without an error, mostly with the mark, and what it calls. So test/exports.sh, which takes out all that is
# wrong, has one in the header and in the C.
function right_export() {
    return (chance(0.8) ? "@noalloc\n" : "") (chance(0.5) ? "pub " : "") "export \"s_one\" fn one_more(c: i64) -> i64 {\n    return half(c) + 1\n}\n\n" \
        (chance(0.5) ? "@noalloc\n" : "") "fn half(c: i64) -> i64 {\n    if c < 2 {\n        return c\n    }\n    return " \
        (chance(0.5) ? "one_more(c / 2)" : "c / 2") "\n}\n\n"
}
BEGIN {
    letter[1] = "one"; letter[2] = "two"
    for (program = seed; program < seed + count; program++) {
        srand(program)
        # Seldom memory gives chains that end well, often gives many errors.
        functions = 3 + one_of(program % 5 == 0 ? 120 : 15)
        sources = program % 3 == 0 ? 0.02 : program % 3 == 1 ? 0.005 : 0.15
        troubles = program % 2 == 0 ? 0.04 : 0
        marks = program % 4 == 0 ? 0.9 : 0.3
        wrong = program % 11 == 0
        exported = program % apart == 3 % apart
        common = "struct Cell {\n    v: i64\n}\n\nstruct Box {\n    p: Pool[i64]\n}\n\nfn both(a: mut i64, b: i64, c: i64) {\n    a = b + c\n}\n\n"
        text[0] = "import one\nimport two\n\n" common (exported ? "export \"s_start\"\n\n" right_export() : "")
        text[1] = "import two\n\n" common
        text[2] = common
        for (k = 0; k < functions; k++) { kinds[k] = substr("fgpqfg", 1 + one_of(6), 1); home[k] = int(one_of(5) * 2 / 4) }
        for (k = 0; k < functions; k++) write_function(k)
        kind = "p"; module = 0; arena = "s"; body = ""; level = 2
        for (k = 0; k < functions; k++) if (chance(0.5)) {
            head = (home[k] ? letter[home[k]] "." : "") kinds[k] "_" k "(" (kinds[k] == "f" || kinds[k] == "p" ? "mut s, " : "") "3, " k ")"
            line(kinds[k] == "p" ? head : kinds[k] == "q" ? "drop " head : "print(" head ")")
        }
        text[0] = text[0] (chance(0.1) ? "@noalloc\n" : "") "fn main() {\n    arena s(1000000) {\n" body "    }\n}\n"
        name = folder "/noalloc_" program
        system("mkdir \"" name "\"")
        printf "%s", text[0] > (name "/main.chi"); close(name "/main.chi")
        for (i = 1; i < 3; i++) { printf "%s", text[i] > (name "/" letter[i] ".chi"); close(name "/" letter[i] ".chi") }
    }
}' < /dev/null

# What takes memory in one marked function after the other, each in the place of `#` in a statement, and where it may not stand, as
# a statement of its own. `deep` calls one function that does, and `deeper` one more.
awk -v folder="$folder" '
BEGIN {
    sources = split("let l: List[i64] = alloc_list(mut a, 4)|let l: []i64 = alloc_zeroed(mut a, 4)|let l = alloc_filled(mut a, 4, 1)|let l: Pool[i64] = alloc_pool(mut a, 4)|let l = Box{p: alloc_pool(mut a, 4)}|print(copy_string(mut a, [97]))|print(copy_string(mut a, [97]).len)|arena l(64) {}|arena l(deep(mut a, 1)) {}|deep_call(mut a)|defer deep_call(mut a)|print(deep(mut a, 1))|drop deep(mut a, 1)|print(deeper(mut a, 1))|drop maybe(mut a)|drop right(1)|right_call(mut a)|drop marked(mut a, 1)|print(right(deep(mut a, 1)))|print(marked(mut a, right(1)) + 1)|print(deep(mut a, deep_plain(1)))|print(-deep(mut a, 1))|print(not (deep(mut a, 1) == 1))|print([1, deep(mut a, 1)][0])|var v = [1, 2];v[deep(mut a, 1)] = 1|var v = [1, 2];v[1] += deep(mut a, 1)|print(i32(deep(mut a, 1)))|let v = Box2{v: deep(mut a, 1)}|let v: Option[i64] = Some(deep(mut a, 1))|assert(true or deep(mut a, 1) == 1)|print(select(true, 1, deep(mut a, 1)))|print(wrapping_add(1, deep(mut a, 1)))", source, "|")
    shapes = split("#|if c {;#;}|if c {} else {;#;}|if c {} else if not c {;#;}|for i in 0..3 {;#;}|for c {;#;}|match o {;Some(x) {;#;};None {};}|match o {;Some(x) {};None {;#;};}|if o is Some(x) {;#;}|if o is None {;#;}|return;#|let u: i64;#;print(u)|let u: i64;print(u);#|for {;break;};#|for {};#|#;break|break;#|arena b(8) {;#;}", shape, "|")
    for (s = 1; s <= sources; s++) {
        file = folder "/grid_noalloc_" s ".chi"
        printf "struct Box {\n    p: Pool[i64]\n}\nstruct Box2 {\n    v: i64\n}\n" > file
        printf "fn deep(a: mut Arena, n: i64) -> i64 {\n    let l: []u8 = alloc_zeroed(mut a, 1)\n    return n\n}\nfn deeper(a: mut Arena, n: i64) -> i64 {\n    return deep(mut a, n)\n}\nfn deep_call(a: mut Arena) {\n    drop deeper(mut a, 1)\n}\nfn deep_plain(n: i64) -> i64 {\n    arena a(8) {}\n    return n\n}\nfn maybe(a: mut Arena) -> Option[i64] {\n    return Some(deeper(mut a, 1))\n}\nfn right(n: i64) -> i64 {\n    return n\n}\nfn right_call(a: mut Arena) {\n    drop right(1)\n    drop marked(mut a, 1)\n}\n@noalloc\nfn marked(a: mut Arena, n: i64) -> i64 {\n    drop right(1)\n    return n\n}\n" > file
        # At most 19 errors, so that none is left out.
        for (i = 1; i <= shapes; i++) {
            text = shape[i]
            sub(/#/, source[s], text)
            gsub(/;/, "\n", text)
            printf "@noalloc\nfn test_%d(a: mut Arena, c: bool, o: Option[i64]) {\n%s\n}\n", i, text > file
        }
        printf "fn main() {}\n" > file
        close(file)
    }
}' < /dev/null

# A chain of calls in which only the last function, without the mark, takes memory: in both orders, and as a circle. Either only `main`
# has the mark, so its E5018 is found over all calls, or every 5,000th function too, and then only the nearest one has it.
# test/compile_edge.sh asks for an E5018 in each.
for kind in up down circle; do
    for marks in main many; do
        awk -v kind=$kind -v marks=$marks 'BEGIN {
            n = 50000
            for (k = 0; k < n; k++) {
                i = kind == "down" ? n - 1 - k : k
                if (marks == "many" && i % 5000 == 0) print "@noalloc"
                printf "fn link_%d() {\n", i
                if (i < n - 1) printf "link_%d()\n", i + 1
                else { if (kind == "circle") print "link_0()"; print "arena a(8) {}" }
                print "}"
            }
            print "@noalloc\nfn main() {\nlink_0()\n}"
        }' < /dev/null > "$folder/noalloc_chain_${kind}_$marks.chi"
    done
done
