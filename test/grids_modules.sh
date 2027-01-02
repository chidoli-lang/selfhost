#!/bin/sh
# Makes programs of several modules for test/compile_edge.sh in the folder that is given, as test/grids.sh does
# (section 23). Each function has one error at most (13.3).
#
#   grid_names_*   each kind of declaration of another module, public or not, in each place where a name can stand
#   grid_arms_*    two patterns, each right or wrong in each way, for a value of each kind
#   grid_deeper_*  the same in a module that the main one imports
#   circle_*       all ways in which three modules can import each other, with uses of all names
#   lost_*         a declaration that needs something from an import with an error, and all that depends on the declaration
#   far_*          such a declaration in another module, in each place where a name can stand, beside a type that is lost too
#   many_*         19 to 22 errors in three modules, and the limit of 20 in each of them (17.3)
#   order_*        an error of each phase, or none, in each of three modules
set -eu
LC_ALL=C
export LC_ALL
folder=$1
parts=$(mktemp -d)
trap 'rm -rf "${parts:?}"' EXIT
mkdir "$parts/m" "$parts/d"
cat > "$parts/m/m.chi" << 'END'
import other
pub let c = 3
let pc = 3
pub let bad: zork = 1
pub let arr: [3]i64 = [1, 2, 3]
pub struct S {
    v: i64
}
struct PS {
    v: i64
}
pub struct BadS {
    v: zork2
}
pub union U {
    A(i64)
    B
}
union PU {
    A(i64)
    B
}
pub type D = distinct i64
type PD = distinct i64
pub fn f(a: i64) -> i64 {
    return a
}
fn pf(a: i64) -> i64 {
    return a
}
pub fn no(a: i64) {}
pub fn r(a: i64) -> Option[i64] {
    return Some(a)
}
pub fn badf(a: zork3) -> zork4 {
    for {}
}
pub fn twice(a: i64) -> i64 {
    return a
}
pub struct twice {
    v: i64
}
pub fn hides() -> PS {
    for {}
}
pub struct GS[T] {
    v: T
}
struct PGS[T] {
    v: T
}
pub struct Keeps[T] {
    v: PGS[T]
}
pub struct BadGS[T] {
    v: zork7
    w: T
}
pub union GU[T] {
    A(T)
    B
}
union PGU[T] {
    A(T)
    B
}
pub fn gf[T](a: T) -> T {
    return copy(a)
}
fn pgf[T](a: T) -> T {
    return copy(a)
}
pub fn badgf[T](a: T, b: zork8) -> T {
    return copy(a)
}
END
cat > "$parts/m/other.chi" << 'END'
pub let c = 3
pub struct S {
    v: i64
}
END
cp "$parts/m/"* "$parts/d"
cat > "$parts/d/main.chi" << 'END'
import deep
fn main() {}
END
cat > "$parts/head" << 'END'
import m
import doubt
import double
import double
struct T {
    v: i64
}
union U {
    A(i64)
    B
}
fn o() -> Option[i64] {
    return None
}
fn change(a: mut i64) {}
fn take(a: i64) {}
END
cp "$parts/m/other.chi" "$parts/m/double.chi"
cp "$parts/m/other.chi" "$parts/d/double.chi"
# `%T` is where a type stands, `%X` where anything else does, and `%Y` is the name before the dot.
cat > "$parts/forms" << 'END'
fn g#() {\nlet y = %X\nprint(y + "a")\n}
fn g#() {\nlet y: %T = zeroed()\nlet z: bool = y\n}
fn g#() {\nlet y: bool = %X\n}
fn g#() {\nlet y: bool = %X(1)\n}
fn g#() {\nlet y: bool = %X(true)\n}
fn g#() {\nlet y: bool = %X("a" + 1)\n}
fn g#() {\nlet y = %X()\n}
fn g#() {\n%X(1)\n}
fn g#() {\n%X(1, 2)\n}
fn g#() {\ndrop %X(1)\n}
fn g#() {\ndefer %X(1)\n}
fn g#() {\nlet y: bool = %X{v: 1}\n}
fn g#() {\nlet y = %X{v: true}\n}
fn g#() {\nlet y = %X{v: 1, zork5: 2}\n}
fn g#() {\nlet y: bool = %X.A(1)\n}
fn g#() {\nlet y: bool = %X.A(true)\n}
fn g#() {\nlet y: bool = %X.B\n}
fn g#() {\nlet y: bool = %X.Zork\n}
fn g#() {\nlet y: bool = %X.Zork(1)\n}
fn g#() {\nlet y: bool = %X[0]\n}
fn g#() {\nlet y: bool = %X.len\n}
fn g#() {\nlet y: bool = %X.v\n}
fn g#() {\n%X = 1\n}
fn g#() {\n%X += true\n}
fn g#() {\nchange(mut %X)\n}
fn g#() {\nchange(mut %X[0])\n}
fn g#() {\ntake(%X)\n}
fn g#(u: ref %T) {\nmatch u {\n%X.A(p) {\nlet y: bool = p\n}\n%X.B {}\n}\n}
fn g#(u: ref m.U) {\nmatch u {\n%X.A(p) {}\nm.U.B {}\n}\n}
fn g#(u: ref m.U) {\nmatch u {\n%X(p) {}\nm.U.B {}\nm.U.A {}\n}\n}
fn g#(u: ref U) {\nmatch u {\n%X.A(p) {\nlet y: bool = p\n}\nU.B {}\n}\n}
fn g#(u: ref m.U) {\nif u is %X.A(p) {\nlet y: bool = p\n}\n}
fn g#(u: ref m.U) {\nif u is %X.B {\nlet y: bool = 1\n}\n}
fn g#(u: ref m.U) {\nif u is %X {\nlet y: bool = 1\n}\n}
fn g#() {\nif o() is %X(p) {\nlet y: bool = p\n}\n}
fn g#() {\nif %X(1) is Some(p) {\nlet y: bool = p\n}\n}
fn g#() {\nif %X is Some(p) {\nlet y: bool = p\n}\n}
fn g#(a: %T) {\nlet y: bool = a\n}
fn g#(a: ref %T) {\nlet y: bool = a.v\n}
fn g#(a: mut %T) {\na = true\n}
fn g#(a: ref []%T) {\nlet y: bool = a[0].v\n}
fn g#(a: ref Option[%T]) {}
fn g#(a: ref [%X]u8) {\nlet y: bool = a.len\n}
fn g#() -> %T {\nreturn true\n}
fn g#() -> Option[%T] {\nreturn Some(true)\n}
fn g#() -> i64 {\nreturn %X\n}
fn g#() {\nlet y: bool = %X(1) + 1\n}
fn g#() {\nlet y: [2]%T = [true, 1]\n}
fn g#() {\nlet y: [%X]i64 = filled(true)\n}
fn g#() {\nfor i in 0..%X {\nlet y: bool = i\n}\n}
fn g#() {\nif %X {}\n}
fn g#() {\nlet y = -%X\nlet z: bool = y\n}
fn g#() {\nlet %Y = 1\nlet z: bool = %Y\n}
fn g#() {\nlet m = 1\n}
fn g#() {\nlet y: bool = select(true, %X, %X)\n}
fn g#() {\narena a(64) {\nlet y: []%T = alloc_zeroed(mut a, true)\n}\n}
let g# = %X
let g#: bool = %X
let g#: %T = zeroed()
let g#: %T = 1
let g#: bool = %X(1)
let g#: bool = %X(true)
let g# = %X("a" + 1)
let g# = %X(zork6)
let g#: bool = %X{v: 1}
let g# = %X{v: true}
let g#: bool = %X.A(1)
let g# = %X.A(true)
let g#: bool = %X.B
let g# = %X.Zork
let g# = %X[0]
let g#: bool = %X.len
let g#: bool = %X + 1
let g#: [%X]u8 = filled(true)
let g#: [2]%T = [1, 1]
pub let g# = %X
pub let g#: %T = zeroed()
struct g# {\na: %T\n}
pub struct g# {\na: %T\n}
pub struct g# {\na: [2]Option[%T]\n}
struct g# {\na: [%X]u8\n}
struct g# {\na: Handle[%T]\n}
struct g# {\na: Pool[%T]\n}
union g# {\nA(%T)\nB\n}
pub union g# {\nA(%T)\nB\n}
type g# = distinct %T
pub type g# = distinct %T
pub fn g#(a: %T) {}
pub fn g#(a: ref []%T) {}
pub fn g#() -> %T {\nfor {}\n}
pub fn g#() -> Option[%T] {\nreturn None\n}
pub fn g#() {\nlet y: %T = zeroed()\n}
END
# What is used: by kind, public or not, doubtful, not there, and names that are not of a module.
echo 'm.c m.pc m.bad m.arr m.S m.PS m.BadS m.U m.PU m.D m.PD m.f m.pf m.no m.r m.badf m.twice m.hides m.zork
    m.other m.print m.i64 m.Option m.Some m.main doubt.c double.c double.S zork.c T.v U.A i64.c print.c g0.v
    m doubt double T U zork m.GS m.PGS m.Keeps m.BadGS m.GU m.PGU m.gf m.pgf m.badgf' | tr -s ' \n' '\n\n' |
    while read -r name; do
        # An error in the syntax would hide those of the other functions. Only a name with an upper-case letter
        # can be a type or have a `{` or a case after it, and only after a module is `name.name(` a call.
        case $name in
        U.A) grep -v '%T\|%X[{]\|%X[.]\|defer\|drop\|mut %X\|[{].n%X' "$parts/forms" ;;
        [A-Z]*.* | zork.* | i64.* | print.* | g0.*) grep -v '%T\|%X[{]\|%X[.]\|%X[(]\|mut %X\|[{].n%X' "$parts/forms" ;;
        *.[A-Z]* | [A-Z]*) cat "$parts/forms" ;;
        *) grep -v '%T\|%X[{]\|%X[.][A-Z]' "$parts/forms" ;;
        esac | sed -e "s/%[XT]/$name/g" -e "s/%Y/${name%%.*}/g"
    done > "$parts/uses"
# Generic types with a type in brackets, which only a type can have.
for name in m.GS m.PGS m.Keeps m.BadGS m.GU m.PGU m.S m.zork; do
    for kind in i64 m.S m.PS m.zork9 'm.GS[i64]' 'm.PGS[i64]' doubt.S; do
        grep '%T' "$parts/forms" | grep -v '%X' | sed "s/%T/$name[$kind]/g"
    done
done >> "$parts/uses"
test/functions.sh "$folder" names 9 "$parts/head" "$parts/m" < "$parts/uses"
test/functions.sh "$folder" deeper 9 "$parts/head" "$parts/d" deep.chi < "$parts/uses"
awk 'BEGIN {
    count = split("m.U.A(p) m.U.A m.U.B m.U.Zork U.A(p) Zork.A(p) Some(p) Ok m.PU.B m.zork.B m.S.A(p) doubt.U.A(p) m.twice.A(p) m.U m.U(p) m.zork", pattern, " ")
    values = split("m.U U m.PU m.zork Option[m.U] i64 m.twice", value, " ")
    for (v = 1; v <= values; v++) for (one = 1; one <= count; one++) for (two = 1; two <= count; two++) {
        printf "fn g#(u: ref %s) {\\nmatch u {\\n%s {}\\n%s {}\\n}\\n}\n", value[v], pattern[one], pattern[two]
    }
}' > "$parts/uses"
test/functions.sh "$folder" arms 9 "$parts/head" "$parts/m" < "$parts/uses"

awk -v folder="$folder" "$(cat test/fresh.awk)"'
    function bit(n) { return int(graph / 2 ^ n) % 2 }
    BEGIN {
        split("main a b", name, " ")
        for (graph = 0; graph < 512; graph++) {
            # Without the third module in the program, one of them is enough.
            if (!bit(1) && !bit(2)) continue
            if (!(bit(2) || bit(1) && bit(5)) && (bit(6) || bit(7) || bit(8))) continue
            if (!(bit(1) || bit(2) && bit(7)) && (bit(3) || bit(4) || bit(5))) continue
            program = folder "/circle_" graph
            system("mkdir " program)
            for (i = 1; i <= 3; i++) {
                file = program "/" name[i] ".chi"
                fresh(file, folder)
                # The order of the imports is turned in every second program.
                for (k = 1; k <= 3; k++) {
                    j = graph % 2 ? 4 - k : k
                    if (bit((i - 1) * 3 + j - 1)) print "import", name[j] > file
                }
                print "pub let c = 1\npub fn f() {}" > file
                for (j = 1; j <= 3; j++) {
                    printf "fn u%d() {\n    let y: bool = %s.c\n}\n", j, name[j] > file
                    # Without the import this would be an error of the syntax, and it would hide all others.
                    if (bit((i - 1) * 3 + j - 1)) printf "fn w%d() {\n    %s.zork()\n}\n", j, name[j] > file
                }
                if (i == 1) print "fn main() {}" > file
                close(file)
            }
        }
        # The import has no file, a wrong name or a taken one; or it is in a circle, or right.
        imports = split("gone Gone print a b", lost, " ")
        # `@` is the module, `;` the end of a line.
        types = split("struct T {;v: @.V;}|union T {;A(@.V);B;}|type T = distinct @.V|struct T {;v: [@.n]i64;}|struct T {;v: T2;};struct T2 {;v: @.V;}|struct T {;v: @.V;w: zork;}", type, "|")
        values = split("let k = @.n|let k: @.V = 1|let k: [@.n]i64 = zeroed()|let k = @.f(1)|let k = @.V{v: 1}|let k: i64 = @.n|let k = @.n + 1|let k: bool = @.n + 1|let k = k2;let k2 = @.n", value, "|")
        heads = split("fn g(a: @.V) -> i64 {;return true;}|fn g(a: i64) -> @.V {;return 1;}|fn g(a: i64) -> i64 {;return @.f(a);}|fn g(a: i64) -> Option[@.V] {;return 1;}|fn g(a: i64) -> i64 {;let b: bool = @.n;return b;}", head, "|")
        for (i = 1; i <= imports; i++) for (j = 1; j <= types + values + heads; j++) {
            program = folder "/lost_" i "_" j
            system("mkdir " program)
            file = program "/main.chi"
            fresh(file, folder)
            print "import a\nfn main() {}" > file
            close(file)
            file = program "/b.chi"
            print "pub let n = 2\npub struct V {\n    v: i64\n}\npub fn f(a: i64) -> i64 {\n    return a\n}" > file
            close(file)
            file = program "/a.chi"
            if (j <= types) text = type[j] ";pub let p1: Result[Handle[T]] = Ok;pub fn p2(a: ref T) {};pub fn p3() -> Option[T] {;return None;};pub struct P4 {;v: [2]T;};fn p5(a: T) -> bool {;return a;};fn p6(a: T) {;p6(1, 2);}"
            else if (j <= types + values) text = value[j - types] ";pub let p1: [k]i64 = zeroed();fn p2() {;let a: str = k;};fn p3() {;k = 1;};fn p4() {;k();};fn p5() {;let a: k = 1;};struct P6 {;v: [k]bool;};fn p7(a: P6) -> i64 {;return a;}"
            else text = head[j - types - values] ";fn p1() {;g(1);};fn p2() {;drop g();};fn p3() {;let a: str = g(1);};fn p4() {;let a: g = 1;};let p5: bool = g(1)"
            gsub(/@/, lost[i], text)
            gsub(/;/, "\n", text)
            printf "import %s\n%s\n", lost[i], text > file
            close(file)
        }
        kinds = split("pub struct X {;v: @.V;}|pub union X {;A(@.V);B;}|pub type X = distinct @.V|pub let x = @.n|pub let x: @.V = 1|pub fn x(a: @.V) -> i64 {;return 1;}|pub fn x(a: i64) -> @.V {;return 1;}|pub fn x(a: i64) -> i64 {;return @.f(a);}", kind, "|")
        # `^` is the name in the module, `#` a type that is lost.
        places = split("[a.^ - 1]i64|[a.^]i64|a.^|[]a.^|[][a.^ - 1]i64|Option[a.^]|Handle[a.^]|[2]Result[a.^]", place, "|")
        uses = split("let b: bool = a.^|a.^(1, 2)|let b = a.^ + true|let b: a.^ = true|let b = a.^{w: 1}|let b = a.^.A(1, 2)|a.^ = 1|let b: [a.^]i64 = true|let b: str = a.^(1)|let b = a.^.w|drop a.^(zork)|for b in 0..a.^ {;zork();}|if a.^ is Some(b) {;zork();}", use, "|")
        for (i = 1; i <= imports; i++) for (j = 1; j <= kinds; j++) for (side = 0; side < 4; side++) {
            program = folder "/far_" i "_" j "_" side
            system("mkdir " program)
            file = program "/b.chi"
            print "pub let n = 2\npub struct V {\n    v: i64\n}\npub fn f(a: i64) -> i64 {\n    return a\n}" > file
            close(file)
            file = program "/a.chi"
            text = kind[j]
            gsub(/@/, lost[i], text)
            gsub(/;/, "\n", text)
            printf "import %s\n%s\n", lost[i], text > file
            close(file)
            text = "fn main() {};"
            # A literal or a case with such a name is an error of the syntax.
            if (side == 3) for (k = 1; k <= uses; k++) text = text "fn u" k "() {;" (j > 3 && use[k] ~ /\{w|\.A/ ? "zork()" : use[k]) ";};"
            else for (k = 1; k <= places; k++) {
                text = text "fn p" k "(c: mut " place[k] (side ? ", d: #.V" : "") ") -> i64 {;return 1;};"
                text = text "fn r" k "(" (side == 1 ? "d: #.V" : "") ") -> " (side == 2 ? "Result[" place[k] ", #.V]" : place[k]) " {;return zork;};"
            }
            gsub(/\^/, j < 4 ? "X" : "x", text)
            gsub(/#/, lost[i], text)
            gsub(/;/, "\n", text)
            file = program "/main.chi"
            fresh(file, folder)
            # `a` is there already.
            printf "import a\nimport %s\n%s", (lost[i] == "a" ? "b" : lost[i]), text > file
            close(file)
        }
        for (i = 0; i < 12; i++) {
            program = folder "/many_" i
            system("mkdir " program)
            first = i % 3 == 0 ? 0 : i % 3 == 1 ? 10 : 20 + int(i / 3)
            second = i % 3 == 0 ? 20 + int(i / 3) : i % 3 == 1 ? 9 + int(i / 3) : 1
            split(first " " second " " (i % 3 == 1 ? 0 : 1), errors, " ")
            for (k = 1; k <= 3; k++) {
                file = program "/" name[k] ".chi"
                fresh(file, folder)
                if (k == 1) print "import a\nimport b\nfn main() {}" > file
                for (n = 0; n < errors[k]; n++) printf "fn f%d() {\n    x()\n}\n", n > file
                close(file)
            }
        }
        # `;` is the end of a line: some versions of awk split at each LF too.
        count = split("fn e() {}|let e = \"|fn e( {}|fn e() {;zork();}|fn e() {;let y: i64;print(y);}|let e: [70000000]u8 = filled(1)|fn e(a: ref str) {;let b: str = a;print(c);}|import gone", error, "|")
        for (i = 1; i <= count; i++) gsub(/;/, "\n", error[i])
        for (one = 1; one <= count; one++) for (two = 1; two <= count; two++) for (three = 1; three <= count; three++) {
            program = folder "/order_" one "_" two "_" three
            system("mkdir " program)
            file = program "/main.chi"
            fresh(file, folder)
            printf "%s", (one == count ? error[one] "\n" : "") "import a\nimport b\n" > file
            printf "%s\n", (one == count ? "" : error[one] "\n") "fn main() {}" > file
            close(file)
            # The third one is imported by both, so its place follows from the first import.
            file = program "/a.chi"
            printf "import b\n%s\n", error[two] > file
            close(file)
            file = program "/b.chi"
            print error[three] > file
            close(file)
        }
    }'
