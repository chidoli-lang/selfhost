#!/bin/sh
# Makes programs for test/compile_edge.sh in the folder that is given, in which declarations stand after their uses. Run it after
# the scripts that make the other programs.
#
#   grid_run_orders_*  a generic type in a field of another one in a field of a struct, each in each kind of type, with the
#                      declarations in four orders. Each runs: what is wrong in the order of the types in C is seen only then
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

for file in "$here"/programs/*.chi "$folder"/small_*.chi "$folder"/grid_generic_*.chi; do
    awk -f "$here/reverse.awk" "$file" > "$folder/turned_$(basename "$file")"
done
