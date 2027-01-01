#!/bin/sh
# Makes programs of several modules for test/compile_edge.sh in the folder that is given, as test/grids.sh does
# (section 23). Each function has one error at most (13.3).
#
#   grid_names_*   each kind of declaration of another module, public or not, in each place where a name can stand
#   grid_arms_*    two patterns, each right or wrong in each way, for a value of each kind
#   grid_deeper_*  the same in a module that the main one imports
#   circle_*       all ways in which three modules can import each other, with uses of all names
#   order_*        an error of each phase, or none, in each of three modules
set -eu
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
cat > "$parts/forms" << 'END'
fn g#() {\nlet y = %X\nprint(y + "a")\n}
fn g#() {\nlet y: %X = zeroed()\nlet z: bool = y\n}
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
fn g#(u: ref %X) {\nmatch u {\n%X.A(p) {\nlet y: bool = p\n}\n%X.B {}\n}\n}
fn g#(u: ref m.U) {\nmatch u {\n%X.A(p) {}\nm.U.B {}\n}\n}
fn g#(u: ref m.U) {\nmatch u {\n%X(p) {}\nm.U.B {}\nm.U.A {}\n}\n}
fn g#(u: ref U) {\nmatch u {\n%X.A(p) {\nlet y: bool = p\n}\nU.B {}\n}\n}
fn g#(u: ref m.U) {\nif u is %X.A(p) {\nlet y: bool = p\n}\n}
fn g#(u: ref m.U) {\nif u is %X.B {\nlet y: bool = 1\n}\n}
fn g#(u: ref m.U) {\nif u is %X {\nlet y: bool = 1\n}\n}
fn g#() {\nif o() is %X(p) {\nlet y: bool = p\n}\n}
fn g#() {\nif %X(1) is Some(p) {\nlet y: bool = p\n}\n}
fn g#() {\nif %X is Some(p) {\nlet y: bool = p\n}\n}
fn g#(a: %X) {\nlet y: bool = a\n}
fn g#(a: ref %X) {\nlet y: bool = a.v\n}
fn g#(a: mut %X) {\na = true\n}
fn g#(a: ref []%X) {\nlet y: bool = a[0].v\n}
fn g#(a: ref Option[%X]) {}
fn g#(a: ref [%X]u8) {\nlet y: bool = a.len\n}
fn g#() -> %X {\nreturn true\n}
fn g#() -> Option[%X] {\nreturn Some(true)\n}
fn g#() -> i64 {\nreturn %X\n}
fn g#() {\nlet y: bool = %X(1) + 1\n}
fn g#() {\nlet y: [2]%X = [true, 1]\n}
fn g#() {\nlet y: [%X]i64 = filled(true)\n}
fn g#() {\nfor i in 0..%X {\nlet y: bool = i\n}\n}
fn g#() {\nif %X {}\n}
fn g#() {\nlet y = -%X\nlet z: bool = y\n}
fn g#() {\nlet %Y = 1\nlet z: bool = %Y\n}
fn g#() {\nlet m = 1\n}
fn g#() {\nlet y: bool = select(true, %X, %X)\n}
fn g#() {\narena a(64) {\nlet y: []%X = alloc_zeroed(mut a, true)\n}\n}
let g# = %X
let g#: bool = %X
let g#: %X = zeroed()
let g#: %X = 1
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
let g#: [2]%X = [1, 1]
pub let g# = %X
pub let g#: %X = zeroed()
struct g# {\na: %X\n}
pub struct g# {\na: %X\n}
pub struct g# {\na: [2]Option[%X]\n}
struct g# {\na: [%X]u8\n}
struct g# {\na: Handle[%X]\n}
struct g# {\na: Pool[%X]\n}
union g# {\nA(%X)\nB\n}
pub union g# {\nA(%X)\nB\n}
type g# = distinct %X
pub type g# = distinct %X
pub fn g#(a: %X) {}
pub fn g#(a: ref []%X) {}
pub fn g#() -> %X {\nfor {}\n}
pub fn g#() -> Option[%X] {\nreturn None\n}
pub fn g#() {\nlet y: %X = zeroed()\n}
END
# What is used: by kind, public or not, doubtful, not there, and names that are not of a module.
echo 'm.c m.pc m.bad m.arr m.S m.PS m.BadS m.U m.PU m.D m.PD m.f m.pf m.no m.r m.badf m.twice m.hides m.zork
    m.other m.print m.i64 m.Option m.Some m.main doubt.c double.c double.S zork.c T.v U.A i64.c print.c g0.v
    m doubt double T U zork' | tr -s ' \n' '\n\n' |
    while read -r name; do
        sed -e "s/%X/$name/g" -e "s/%Y/${name%%.*}/g" "$parts/forms"
    done > "$parts/uses"
test/functions.sh "$folder" names 9 "$parts/head" "$parts/m" < "$parts/uses"
test/functions.sh "$folder" deeper 9 "$parts/head" "$parts/d" deep.chi < "$parts/uses"
awk 'BEGIN {
    count = split("m.U.A(p) m.U.A m.U.B m.U.Zork U.A(p) Zork.A(p) Some(p) Ok m.PU.B m.zork.B m.S.A(p) doubt.U.A(p) m.twice.A(p) zork.U.B m.U m.U(p) m.zork", pattern, " ")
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
                    printf "fn w%d() {\n    %s.zork()\n}\n", j, name[j] > file
                }
                if (i == 1) print "fn main() {}" > file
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
