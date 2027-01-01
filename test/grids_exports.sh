#!/bin/sh
# Makes programs with exported functions for test/exports.sh in the folder that is given (section 35). Each
# declaration has one error at most (13.3).
#
#   types_*    each type as a parameter with each mode and as the result, with and without an arena beside it
#   names_*    names in C, right and wrong, of the start line and of functions
#   two_*      two errors in one exported function, of all pairs of places in it
#   lines_*    start lines, exported functions and `main`, in all orders, in the main module and in another one
#   worlds_*   what a function that opens a world returns, and its use, with a pool, a list and a slice in the world
set -eu
folder=$1
parts=$(mktemp -d)
trap 'rm -rf "${parts:?}"' EXIT
mkdir "$parts/m"
cat > "$parts/m/m.chi" << 'END_M'
pub struct S {
    v: i64
}
struct PS {
    v: i64
}
pub struct W {
    p: Pool[i64]
}
pub type D = distinct i64
END_M
cat > "$parts/head" << 'END_HEAD'
import m
type D = distinct i64
type B = distinct bool
type BadD = distinct zork
let n = 2
let bad: zork = 1
struct S {
    v: i64
    d: D
    a: [2]u8
}
struct Two {
    s: S
    t: [3]S
}
struct Flag {
    s: S
    b: bool
}
struct Deep {
    f: [2]Flag
}
struct Maybe {
    o: Option[i64]
}
struct None0 {
    a: [0]i64
}
struct Bad {
    v: zork
}
struct Around {
    v: Bad
    w: i64
}
struct AroundFlag {
    b: bool
    v: Bad
}
struct W {
    p: Pool[S]
    n: i64
}
struct BadW {
    p: Pool[zork]
}
struct ListW {
    n: i64
    l: List[S]
}
struct SliceW {
    s: []D
}
struct BadList {
    l: List[zork]
}
struct BadSlice {
    s: []Bad
    n: i64
}
union U {
    A
}
export "a_start"
END_HEAD
echo 'i8 i16 i32 i64 u8 u16 u32 u64 f32 f64 bool str D B BadD S Two Flag Deep Maybe None0 Bad Around AroundFlag
    W BadW ListW SliceW BadList BadSlice U Arena zork n f0 m m.S m.PS m.W m.D m.zork Option[i64] Option[Bad] Result[i64,bool] Result[S] List[i64]
    List[Bad] Pool[i64] Pool[Bad] Handle[i64] Handle[Bad] Handle[zork]' | tr -s ' \n' '\n\n' | sed 's/,/, /' > "$parts/whole"
{
    cat "$parts/whole"
    for before in '[]' '[2]' '[0]' '[n]' '[zork]' '[bad]' '[3][2]' '[][2]' '[2][]' '[][]' '[][0]'; do
        grep -v '^Arena$\|^str$\|^m$' "$parts/whole" | grep '^[iS-Zbm]\|^D\|^B\|^F\|^Around\|^Handle' |
            grep -v '^i[^6]' | sed "s/^/$before/"
    done
} | awk '
    # Only a name with an upper-case letter or that of a primitive type can be a type.
    /(^|[]])(f0|m|n|m\.zork)$/ { next }
    {
        print "export \"a_f#\" fn f#(a: " $0 ") {}"
        print "export \"a_f#\" fn f#(a: ref " $0 ") {}"
        print "export \"a_f#\" fn f#(a: mut " $0 ") {}"
        print "export \"a_f#\" fn f#() -> " $0 " {\\nfor {}\\n}"
        print "export \"a_f#\" fn f#(a: mut Arena) -> " $0 " {\\nfor {}\\n}"
        print "export \"a_f#\" fn f#(a: mut Arena, b: " $0 ") {}"
        print "export \"a_f#\" fn f#(a: mut Arena, b: mut " $0 ") -> W {\\nfor {}\\n}"
        print "export \"a_f#\" fn f#(a: mut " $0 ", b: bool) -> W {\\nfor {}\\n}"
        print "fn f#(a: " $0 ") {}"
    }' > "$parts/uses"
test/functions.sh "$folder" types 15 "$parts/head" "$parts/m" < "$parts/uses"

awk -v folder="$folder" "$(cat test/fresh.awk)"'
    function begin(name) {
        file = folder "/" name ".chi"
        fresh(file, folder)
    }
    # The worlds again with a list and with slices in the place of each pool (38.7). Form 0 has the pools.
    function in_form(words,    i) {
        if (form == 0) return words
        gsub(/Pool\[i64\]/, form == 1 ? "List[i64]" : "[]i64", words)
        if (form == 3) gsub(/alloc_pool\(mut [ao], [n1]/, "&, 7", words)
        if (form == 3) gsub(/alloc_pool\(mut [ao], [n1], 7/, "@&", words)
        gsub(/@alloc_pool/, "alloc_filled", words)
        gsub(/alloc_pool/, form == 1 ? "alloc_list" : "alloc_zeroed", words)
        return words
    }
    function text(words) { words = in_form(words); gsub(/;/, "\n", words); gsub(/\^/, "    ", words); print words > file }
    BEGIN {
        long = "abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij"
        long = substr(long long long long long long, 1, 254)
        used = "bcmp bzero clock_gettime memchr memcmp memcpy memmove memset memset_pattern16 snprintf sprintf sqrt sqrtf strcpy strlen trunc truncf write writev"
        near = used
        gsub(/ /, "x ", near)
        count = split("a A z9 a_ a__b Main main mainx amain _a __a 9a 9 _ chd chd_ chd_a chdu_a chdt_a chdg_a chdx_a CHD_ CHIDOLI_HEADER CHIDOLI_HEADER_ CHIDOLI_HEADER_a CHIDOLI_HEADER2 int a-b a.b a\\n \\\\ \\\" \\u{61} \\u{6d}ain m\\u{61}in \\u{5f}a \\u{e9} \\u{1F600} \\u{0} \\u{41}bc \\u{000062}c " used " " near "x " long "a " long "ab " long "abc " long "\\u{61}", word, " ")
        word[++count] = ""
        word[++count] = "a b"
        word[++count] = "a\303\251"
        for (i = 1; i <= count; i++) {
            if (i % 20 == 1) {
                begin("names_" int(i / 20))
                print "export \"zz_start\"\n" > file
            }
            printf "export \"%s\" fn f%d() {\n    zork()\n}\n\n", word[i], i > file
            if (i % 20 == 0 || i == count) { print "fn main() {}" > file; close(file) }
        }
        for (i = 1; i <= count; i++) {
            begin("names_start_" i)
            printf "export \"%s\"\n\nexport \"%s\" fn f() {}\n\nexport \"b\" fn g() {}\n\nexport \"%s\" fn h() {\n    g()\n    h()\n    f()\n    print(f())\n}\n\nexport \"\\u{62}\" fn i() {}\n\nfn main() {}\n", word[i], word[i], i % 2 ? "b" : word[i] > file
            close(file)
        }

        # A place in an exported function, and what is right and wrong there.
        places = split("before string name first second result body", place, " ")
        right["before"] = "export"; wrong["before"] = "pub export"
        right["string"] = "\"b_f\""; wrong["string"] = "\"b-f\"|\"b_same\"|\"write\""
        right["name"] = "f"; wrong["name"] = "F|same|print|main|i64"
        right["first"] = "a: i64"; wrong["first"] = "a: zork|a: Hidden|a: Hides|a: str|a: mut bool|A: i64|same: i64|a: mut Arena|a: ref Hidden|a: ref Bad|a: Bad|a: ref []Bad|a: ref [2]Bad|a: ref []Hidden|a: mut [2]Hidden|a: mut AroundH|a: ref AroundBad"
        right["second"] = "b: bool"; wrong["second"] = "b: zork|a: bool|b: ref Option[i64]|b: mut Arena|b: Bad|b: ref Gone"
        right["result"] = "-> i64"; wrong["result"] = "-> zork|-> Hidden|-> D|-> W|-> Option[zork]|-> Bad|-> HiddenW|-> List[i64]"
        right["body"] = "return 1"; wrong["body"] = "let w: bool = a.w;^return 1|return true|zork()|let w: bool = 1;^return 1|arena x(8) {;^^return 1;^};^return W{p: alloc_pool(mut a, 1)}"
        programs = 0
        for (i = 1; i <= places; i++) for (k = i + 1; k <= places; k++) {
            left = split(wrong[place[i]], one, "|")
            other = split(wrong[place[k]], two, "|")
            for (l = 1; l <= left; l++) for (o = 1; o <= other; o++) {
                for (p = 1; p <= places; p++) now[p] = right[place[p]]
                now[i] = one[l]
                now[k] = two[o]
                begin("two_" programs++)
                text("type D = distinct i64;struct Hidden {;^v: i64;};struct HiddenW {;^p: Pool[i64];};struct W {;^p: Pool[i64];};struct Bad {;^v: zork;};struct AroundH {;^v: Hidden;};struct AroundBad {;^v: Bad;^w: i64;};export \"b_start\";export \"b_same\" fn same() {};fn main() {}")
                text(now[1] " " now[2] " fn " now[3] "(" now[4] ", " now[5] ") " now[6] " {;^" now[7] ";}")
                text("fn user() {;^f(1, true);^let y: str = f(true);};fn user2() {;^let y: bool = f(1, true);};fn user3() {;^F(1);^same(1);}")
                close(file)
            }
        }

        count = split("export \"s_a\"|export \"s_b\"|export \"s_f\" fn f() {}|export \"s_g\" fn g() {;^zork();}|export \"s_m\" fn main() {}|fn main() {}|let main = 1|fn user() {;^main();}|pub fn h() {;^let y: bool = main();}|@noalloc;export \"s_h\" fn n() {}|export \"s_x\";export \"s_x\" fn x() {}", line, "|")
        for (i = 1; i <= count; i++) for (k = 0; k <= count; k++) for (l = 0; l <= (k > 0 ? count : 0); l++) {
            if (i == k || i == l || k > 0 && k == l) continue
            begin("lines_" i "_" k "_" l)
            text(line[i])
            if (k > 0) text(line[k])
            if (l > 0) text(line[l])
            close(file)
            if (k > 0) {
                # The same, but all lines after the first one in another module.
                program = folder "/lines_in_" i "_" k "_" l
                system("mkdir " program)
                file = program "/main.chi"
                fresh(file, folder)
                text("import a;" line[i])
                close(file)
                file = program "/a.chi"
                fresh(file, folder)
                text(line[k])
                if (l > 0) text(line[l])
                close(file)
            }
        }

        count = split("return W{p: alloc_pool(mut a, n), n: 1}|return (W{p: alloc_pool(mut a, n), n: 1})|return ((W{p: (alloc_pool(mut a, n)), n: 1}))|return W{p: alloc_pool((mut a), n), n: 1}|return W{p: alloc_pool(mut (a), n), n: 1}|return W{p: alloc_pool(mut o, n), n: 1}|return W{p: alloc_pool(mut (o), n), n: 1}|return W{p: alloc_pool(mut o, true), n: 1}|return W{p: alloc_pool(mut o, n), n: true}|return W{p: alloc_pool(mut a, n), n: true}|return W{p: alloc_pool(mut n, n), n: 1}|return W{p: alloc_pool(mut zork, n), n: 1}|return W{p: alloc_pool(a, n), n: 1}|return W{p: alloc_pool(mut a, n)}|return W{n: 1, p: alloc_pool(mut a, n)}|return W{p: zork, n: 1}|return W{p: 1, n: zork}|return V{q: alloc_pool(mut a, n)}|return V{q: alloc_pool(mut o, n)}|return S{v: 1}|return S{v: true}|return w|return (w)|return w.n|return w.p|return 1|return|return zork|return copy(w)|return zeroed()|return W{p: w.p, n: 1}|return W{p: alloc_pool(mut a, n), n: 1}.n|return open(mut a, n)|return filled(1)|return select(true, W{p: alloc_pool(mut a, n), n: 1}, W{p: alloc_pool(mut a, n), n: 1})|return some(W{p: alloc_pool(mut a, n), n: 1})|let x = W{p: alloc_pool(mut o, n), n: 1};^return W{p: alloc_pool(mut a, n), n: 1}|if n > 1 {;^^return W{p: alloc_pool(mut a, n), n: 1};^};^return W{p: alloc_pool(mut o, n), n: 1}|if n > 1 {;^^return W{p: alloc_pool(mut a, n), n: 1};^}|for {}|print(1)|return W{p: alloc_pool(mut a, n), n: insert_one(mut a)}|return W{p: alloc_pool(mut a, insert_one(mut a)), n: 1}", body, "|")
        uses = split("let x = open(mut o, 1)|var x = open(mut o, 1)|let x: W = open(mut o, 1)|let x: V = open(mut o, 1)|let x: bool = open(mut o, 1)|open(mut o, 1)|defer open(mut o, 1)|drop open(mut o, 1)|open(mut o, true)|open(1)|open()|let x = open(mut o, zork)|let x = open(mut o, 1).n;^^let z: bool = x|let x = open(mut o, 1).zork|print(open(mut o, 1))|take(open(mut o, 1))|look(open(mut o, 1))|look(mut open(mut o, 1))|let x = open|open = 1|let x = (open(mut o, 1))|let x = open(mut o, 1)?|open(mut o, 1)?|if open(mut o, 1) is Some(p) {}|let x = -open(mut o, 1)|let x: [2]i64 = [open(mut o, 1), 1]|let x = [open(mut o, 1), 1]|let x = Some(open(mut o, 1))|look(w);^^step(mut w)|let x = step(mut w)|step(w)|let x: bool = step(mut w)|let x = select(true, 1, open(mut o, 1))|let x = open(mut o, 1) + 1|let x = open(mut o, 1) == 1|let x = copy(open(mut o, 1))", use, "|")
        before = "struct W {;^p: Pool[i64];^n: i64;};struct V {;^q: Pool[i64];};struct S {;^v: i64;};fn insert_one(a: mut Arena) -> i64 {;^return 1;};fn take(x: i64) {};fn look(w: ref W) {};export \"w_start\";export \"w_step\" fn step(w: mut W) -> i64 {;^return 1;};fn main() {}"
        for (form = 0; form < 4; form++) for (i = 1; i <= count; i++) {
            begin("worlds_" form "_" i)
            text(before)
            text("export \"w_open\" fn open(a: mut Arena, n: i64) -> W {;^arena o(64) {;^^var w = W{p: alloc_pool(mut o, 1), n: 2};^^" body[i] ";^};^return W{p: alloc_pool(mut a, 1), n: 1};}")
            text("export \"w_open2\" fn open2(a: mut Arena, n: i64, w: mut W, o: i64) -> W {;^" body[i] ";}")
            text("fn other(a: mut Arena, n: i64, w: mut W, o: i64) -> W {;^" body[i] ";}")
            text("export \"w_bad\" fn bad(a: mut Arena, n: i64, w: mut W, o: i64) -> zork {;^" body[i] ";}")
            close(file)
        }
        for (form = 0; form < 4; form++) for (i = 1; i <= uses; i++) {
            begin("worlds_use_" form "_" i)
            text(before)
            text("export \"w_open\" fn open(a: mut Arena, n: i64) -> W {;^return W{p: alloc_pool(mut a, n), n: 1};}")
            text("fn user() {;^arena o(64) {;^^var w = W{p: alloc_pool(mut o, 1), n: 2};^^" use[i] ";^};}")
            text("export \"w_user\" fn user2(o: mut Arena) -> W {;^var w = W{p: alloc_pool(mut o, 1), n: 2};^" use[i] ";^return W{p: alloc_pool(mut o, 1), n: 1};}")
            close(file)
        }
    }'
