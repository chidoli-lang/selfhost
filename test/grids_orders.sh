#!/bin/sh
# Makes programs for test/compile_edge.sh in the folder that is given, in which declarations stand after their uses. Run it after
# the scripts that make the other programs.
#
#   grid_run_orders_*  a generic type in a field of another one in a field of a struct, each in each kind of type, with the
#                      declarations in four orders. Each runs: what is wrong in the order of the types in C is seen only then
#   grid_generic_circles_*  generic types in types that are in a circle with a constant, so they are checked before each other (6.10)
#   grid_generic_copied_*  `copy` of a generic type with a distinct type somewhere in it, in four orders: whether it is needed (9.3)
#                      must be known when a use stands before the declarations
#   turned_*           the programs of test/programs and test/small_programs.txt and those of test/grids_generics.sh with the declarations
#                      in the opposite order
set -eu
LC_ALL=C
export LC_ALL
folder=$1
here=$(cd "$(dirname "$0")" && pwd)

awk -v folder="$folder" '
    # The type and the value of form `f` with this type and value in it.
    function type(f, inner,    t) { t = types[f]; gsub(/%/, inner, t); return t }
    function value(f, inner,    v) { v = values[f]; gsub(/%/, inner, v); return v }
    BEGIN {
        count = split("%|Option[%]|Result[%, i32]|[2]%|Third[%]|Un[%]|Option[Handle[%]]|List[%]", types, "|")
        split("%|Some(%)|Ok(%)|[%, %]|Third{z: %}|Un.A(%)|None|alloc_list(mut a, 1)", values, "|")
        split("print(o.i.v)||| print(o.i[1].v)|print(o.i.z.v)|||print(o.i.len)", look, "|")
        orders = split("1234 4321 3142 2413", order, " ")
        # With a list in it, the inner one would be managed, and could not stand in a field (38.2).
        for (f = 1; f <= count; f++) for (g = 1; g < count; g++) {
            part[1] = "struct Inner[T] {\n    v: T\n    w: " type(g, "Leaf[T]") "\n}\n"
            part[2] = "struct Leaf[T] {\n    q: T\n    r: u8\n}\n"
            part[3] = "struct Outer {\n    i: " type(f, "Inner[u8]") "\n    n: i32\n}\n"
            part[4] = "struct Third[T] {\n    z: T\n}\nunion Un[T] {\n    A(T)\n    B\n}\n"
            inner = value(f, "Inner{v: 3, w: " value(g, "Leaf{q: 7, r: 1}") "}")
            main = "fn main() {\n    arena a(1000) {\n        let o: Outer = Outer{i: " inner ", n: 1}\n"
            main = main "        print(o.n)\n        " look[f] "\n    }\n}\n"
            for (p = 1; p <= orders; p++) {
                file = folder "/grid_run_orders_" f "_" g "_" p ".chi"
                for (i = 1; i <= 4; i++) printf "%s", part[substr(order[p], i, 1)] > file
                printf "%s", main > file
                close(file)
            }
        }
    }' < /dev/null

awk -v folder="$folder" 'BEGIN {
    outers = split("Mid[u8]|Option[Mid[u8]]|Result[Mid[u8], i32]|Option[Option[Mid[u8]]]|Option[Low]|[2]Option[Low]|Gen[Low]|Gen[Mid[i8]]", outer, "|")
    mids = split("Low|Option[Low]|Gen[Low]|T|Option[T]", mid, "|")
    # Each `;` is the end of a line: some awk also split at an LF.
    values = split("let k = k;|let c: Option[Outer] = None;let k = select(c == c, k, 1);|let c: Outer = zeroed();let k: i64 = c.l.len;", value, "|")
    orders = split("1234 3241 4231 1342 2134", order, " ")
    for (o = 1; o <= outers; o++) for (m = 1; m <= mids; m++) for (v = 1; v <= values; v++) {
        part[1] = "struct Outer {\n    o: " outer[o] "\n    l: [k]u8\n}\n"
        part[2] = "struct Mid[T] {\n    v: " mid[m] "\n    l: [k]u8\n}\n"
        part[3] = "struct Low {\n    s: u8\n    l: [k]u8\n}\n"
        part[4] = value[v]; gsub(/;/, "\n", part[4])
        file = folder "/grid_generic_circles_" count++ ".chi"
        chosen = order[count % orders + 1]
        for (i = 1; i <= 4; i++) printf "%s", part[substr(chosen, i, 1)] > file
        printf "struct Gen[T] {\n    g: T\n}\n" > file
        kinds = split("Outer|Mid[u8]|Option[Low]|Option[Mid[i8]]|" outer[o], kind, "|")
        for (i = 1; i <= kinds; i++) printf "fn use%d(x: ref %s) {\n    let v = x\n}\n", i, kind[i] > file
        printf "fn main() {}\n" > file
        close(file)
    }
}' < /dev/null

awk -v folder="$folder" 'BEGIN {
    kinds = split("Pix|[2]Pix|Option[Pix]|Result[Pix]|In|Ge[Pix]|Handle[Pix]|Ge[T]|T|Un|Ge[Option[Pix]]", kind, "|")
    arguments = split("Pix|i32", argument, "|")
    orders = split("12345 45321 43125 34215", order, " ")
    part[1] = "type Pix = distinct i32\n"
    part[2] = "struct In {\n    a: Pix\n}\nstruct Ge[T] {\n    a: T\n}\nunion Un {\n    A(Pix)\n    B\n}\n"
    for (k = 1; k <= kinds; k++) for (a = 1; a <= arguments; a++) for (o = 1; o <= orders; o++) {
        part[3] = "struct St[T] {\n    f: " kind[k] "\n    g: i32\n}\n"
        part[4] = "fn f(a: ref St[" argument[a] "]) {\n    let x = copy(a)\n}\n"
        part[5] = "fn g(a: ref St[" argument[a] "]) {\n    let y = a\n    let b = [a, a]\n}\n"
        file = folder "/grid_generic_copied_" k "_" a "_" o ".chi"
        for (i = 1; i <= 5; i++) printf "%s", part[substr(order[o], i, 1)] > file
        printf "fn main() {}\n" > file
        close(file)
    }
}' < /dev/null

for file in "$here"/programs/*.chi "$folder"/small_*.chi "$folder"/grid_generic_*.chi; do
    awk -f "$here/reverse.awk" "$file" > "$folder/turned_$(basename "$file")"
done
