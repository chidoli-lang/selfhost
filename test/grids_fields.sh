#!/bin/sh
# Makes programs for test/compile_edge.sh in the folder that is given, as test/grids.sh does: lists and slices as
# fields of a struct (section 38). Each function has one error at most (13.3).
#
#   grid_fields_types_*    each type as a field, alone, first and last, and what the struct is then
#   grid_fields_taken_*    the same with names in doubt: `List`, `Pool` or the type of an element
#   grid_fields_cycles_*   structs that contain themselves, with fields of these types and wrong fields beside that (5.4)
#   grid_fields_values_*   each value for a field of each type, where a literal may stand and where not
#   grid_fields_places_*   the literal in each place where an expression can stand
#   grid_fields_syntax_*    the same where no literal can be written
#   grid_fields_arenas_*   which arguments of one literal may be the same arena (38.2), in phase 6
set -eu
folder=$1

functions() { test/functions.sh "$folder" "$@"; }

cat > "$folder/before" << 'END'
struct Bad {
}
struct P {
    a: i64
    b: u8
}
type D = distinct i64
union U {
    A
    B(i64)
}
struct W {
    p: Pool[i64]
}
struct L {
    l: List[i64]
}
struct S {
    s: []i64
}
END
# The struct of a field is a type of its own for each of them. The functions show whether it is managed.
fields() {
    awk 'BEGIN {
        forms = split("%|List[%]|[]%|Pool[%]|Option[List[%]]|[2][]%|[2]List[%]|Handle[List[%]]|List[[2]%]|[][2]%|List[Option[%]]", form, "|")
        elements = split("i64|bool|P|D|U|[3]u8|Option[i64]|Result[i64, P]|Handle[i64]|Bad|zork|str|Arena|W|L|S|List[i64]|[]i64|Pool[i64]|Q#|[2]Q#|Handle[Q#]|[zork]i64|List[zork]|[]Bad", element, "|")
        places = split("a: %|a: %\\nn: i64|n: i64\\na: %|a: i64\\na: %|a: %\\nm: %", place, "|")
        uses = split("fn u#(q: Q#) {}|fn u#(q: ref Q#) {\\nlet z = q\\n}|fn u#(q: ref Q#) {\\nlet z: str = q.a\\n}|fn u#() {\\nvar q: Q#\\n}|fn u#() -> Q# {\\nfor {}\\n}|let u#: [2]Q# = zeroed()", use, "|")
        for (p = 1; p <= places; p++) for (f = 1; f <= forms; f++) for (e = 1; e <= elements; e++) {
            if (form[f] == "%" && element[e] == "") continue
            type = form[f]; gsub(/%/, element[e], type)
            text = place[p]; gsub(/%/, type, text)
            turn++
            # Each field with two of the uses, and alone with all of them.
            for (u = 1; u <= uses; u++) if (p == 1 || u % 3 == turn % 3) print "struct Q# {\\n" text "\\n}\\n" use[u]
        }
    }'
}
fields | functions fields_types 8 "$folder/before"
# A cycle is reported after wrong names of fields and before wrong types, whatever the struct is.
awk 'BEGIN {
    forms = split("Q#|[2]Q#|[0]Q#|Option[Q#]|Result[i32, Q#]|Result[Q#, i32]|[2]Option[Q#]|Option[[2]Q#]|List[Q#]|[]Q#|Pool[Q#]|List[Option[Q#]]|Handle[Q#]|V#|Option[V#]|List[V#]|T#|[2]T#|[]T#|M#|Option[M#]|[zork]Q#", form, "|")
    others = split("%|a: List[i32]\\n%|%\\na: []i32|a: Pool[i32]\\n%|%\\na: Pool[i32]|a: i32\\n%|a: List[Q#]\\n%|a: List[zork]\\n%|%\\na: str|a: i32\\na: i32\\n%|%\\na: i32\\na: i32|%\\nAa: i32", other, "|")
    uses = split("fn u#(q: Q#) {}|fn u#(q: ref Q#) {\\nlet z = q\\n}|fn u#(q: ref Q#) {\\nlet z: str = q.b\\n}|fn u#() {\\nvar q: [2]Q# = zeroed()\\n}|fn u#() -> Q# {\\nfor {}\\n}|fn u#(q: List[Q#]) {}|let u#: Q# = zeroed()|struct O# {\\ns: List[Q#]\\nt: Option[Q#]\\n}", use, "|")
    for (f = 1; f <= forms; f++) for (o = 1; o <= others; o++) {
        fields = other[o]; gsub(/%/, "b: " form[f], fields)
        helper = ""
        if (form[f] ~ /V#/) helper = "union V# {\\nA(Q#)\\nB\\n}\\n"
        if (form[f] ~ /T#/) helper = "struct T# {\\ns: Q#\\n}\\n"
        if (form[f] ~ /M#/) helper = "struct M# {\\nl: List[i32]\\ns: Q#\\n}\\n"
        for (k = 0; k < 2; k++) {
            turn++
            whole = "struct Q# {\\n" fields "\\n}\\n"
            # The cycle is reported at the first one in the file.
            print (turn % 2 ? helper whole : whole helper) use[turn % uses + 1]
        }
    }
}' | functions fields_cycles 5 "$folder/before"
number=0
for taken in 'fn List() {}' 'struct List {\n}' 'let Pool = 1' 'fn Handle() {}\nfn List() {}' 'P' 'fn i64() {}'; do
    number=$((number + 1))
    if [ "$taken" = P ]; then
        sed 's/^    a: i64$/    a: zork/' "$folder/before" > "$folder/taken"
    else
        { cat "$folder/before"; printf '%b\n' "$taken"; } > "$folder/taken"
    fi
    fields | awk -v n="$number" 'NR % 5 == n % 5' | functions "fields_taken_$number" 7 "$folder/taken"
done

cat > "$folder/before" << 'END'
struct Bad {
}
let bad: i64 = zork
struct P {
    a: i64
    b: u8
}
struct L {
    l: List[i64]
    n: i64
}
struct S {
    s: []i64
    n: i64
}
struct M {
    n: i64
    p: Pool[i64]
    l: List[P]
    s: []Option[i64]
}
struct V {
    l: List[Bad]
    s: []zork
    n: i64
}
fn give(a: mut Arena) -> i64 {
    return 1
}
fn look(l: ref L) -> i64 {
    return 1
}
fn change(l: mut L) {}
fn take(l: i64) {}
export "f_start"
export "f_used" fn used() {}
END
head='a: mut Arena, l: mut List[i64], s: mut []i64, p: mut Pool[i64], x: mut L, y: mut S, n: i64'
awk -v head="$head" 'BEGIN {
    fields = split("L{l: %, n: 1}|S{s: %, n: 1}|M{n: 1, p: %, l: alloc_list(mut a, 1), s: alloc_zeroed(mut a, 1)}|M{n: 1, p: alloc_pool(mut a, 1), l: %, s: alloc_zeroed(mut a, 1)}|M{n: 1, p: alloc_pool(mut a, 1), l: alloc_list(mut a, 1), s: %}|V{l: %, s: alloc_zeroed(mut a, 1), n: 1}|V{l: alloc_list(mut a, 1), s: %, n: 1}", field, "|")
    values = split("alloc_list(mut a, 1)|(alloc_list(mut a, 1))|((alloc_zeroed(mut a, 1)))|alloc_zeroed(mut a, 1)|alloc_filled(mut a, 1, 1)|alloc_filled(mut a, 1, 1.5)|alloc_filled(mut a, 1, Some(1))|alloc_filled(mut a, 1, None)|alloc_filled(mut a, 1, zeroed())|alloc_filled(mut a, 1, zork)|alloc_filled(mut a, 1, bad)|alloc_filled(mut a, zork, 1.5)|alloc_filled(mut a, \"a\", 1)|alloc_filled(mut a, 1, P{a: 1, b: 1})|alloc_filled(mut a, 1, P{a: 1.5, b: 1})|alloc_filled(mut a, 1)|alloc_pool(mut a, 1)|alloc_list(mut a, \"a\")|alloc_list(mut a, bad)|alloc_list(mut a, zork)|alloc_list(a, 1)|alloc_list(mut n, 1)|alloc_list(mut zork, 1)|alloc_list(mut bad, 1)|alloc_list(1)|alloc_list()|alloc_zeroed(mut a, 1.5)|l|s|p|(l)|x.l|y.s|x|y|[1, 2]|[]|1|\"a\"|None|Some(1)|zork|bad|zeroed()|filled(1)|copy(l)|copy(s)|copy(x.l)|select(true, l, l)|select(true, alloc_list(mut a, 1), l)|give(mut a)|take(1)|l[0]|l.len|p.rows|ok_or(None, 1)|L{l: alloc_list(mut a, 1), n: 1}|L{l: alloc_list(mut a, 1), n: 1}.l|Some(alloc_list(mut a, 1))|[alloc_list(mut a, 1)]|-alloc_list(mut a, 1)|alloc_list(mut a, 1)?|alloc_list(mut a, 1).len|alloc_zeroed(mut a, 1)[0]", value, "|")
    places = split("let z = %|let z: L = %|let z: [2]i64 = %|print(%)|let z = (%)|x = %", place, "|")
    for (f = 1; f <= fields; f++) for (v = 1; v <= values; v++) for (p = 1; p <= places; p++) {
        text = field[f]; sub(/%/, value[v], text)
        line = place[p]; sub(/%/, text, line)
        printf "fn q#(%s) {\\n%s\\n}\n", head, line
    }
    # What can come out of an opening function.
    for (f = 1; f <= fields; f++) for (v = 1; v <= values; v++) {
        text = field[f]; sub(/%/, value[v], text); type = substr(text, 1, 1)
        printf "export \"f_q#\" fn q#(a: mut Arena, l: ref []i64, x: mut L, y: mut S, n: i64) -> %s {\\nreturn %s\\n}\n", type, text
    }
}' | functions fields_values 15 "$folder/before"
{
    cat << 'END'
let z = %
var z = %
let z = (%)
let z = ((%))
let z: L = %
let z: S = %
let z: i64 = %
let z: zork = %
let z: [1]L = [%]
let z: Option[L] = Some(%)
let z: L = %\nlet y2: str = z.n
let z = %.n
let z = %.l
let z = %.l.len
let z = %.l[0]
let z = (%).zork
let z = [%]
let z = [%, %]
let z = Some(%)
let z = Ok(%)
let z = -%
let z = not %
let z = % + %
let z = % == %
let z = %[0]
let z = %?
let z = copy(%)
let z = select(true, %, %)
let z = select(true, x, x)
let z = select(true, 1, %)
let z = look(%)
let z = zork(%)
let z = bad(%)
let z = P{a: %, b: 1}
let z = L{l: %, n: 1}
let z = L{l: alloc_list(mut a, 1), n: %.n}
let z = L{l: alloc_list(mut a, %.n), n: 1}
let z = i64(%)
let z = s[%]
let z = s[%.n]
let z: []i64 = alloc_filled(mut a, 1, %)
let z: []i64 = alloc_filled(mut a, %, 1)
let z: List[L] = alloc_list(mut a, 1)
let z: []S = alloc_zeroed(mut a, 1)
let z: L
var z: S
let z: L = zeroed()
let z: L = x
let z = x
let z = (x)
let z = copy(x)
let z: L = copy(x)
let z: L = filled(1)
let z: L = None
x = %
x = x
x.l = %
x.l = alloc_list(mut a, 1)
x.l = x.l
x.l = l
y.s = alloc_zeroed(mut a, 1)
y.s = s
x.n = %
x.n += %
x += %
x[0] = 1
l[0] = %
print(%)
print(x)
print(x.l)
print(y.s)
look(%)
change(%)
look(x)\nchange(mut x)
change(x)
look(mut x)
take(%)
take(x)
take(x.l)
append(mut l, %)
append(mut l, x)
return %
return
return x
return %.n
drop look(%)
defer look(%)
if % {}
if (%) {}
if (%).n == 1 {}
if (%) is Some(k) {}
if x is Some(k) {}
if look(%) == 1 {}
for i in 0..% {}
for i in (%)..1 {}
for i in 0..look(%) {}
for (%) {}
match (%) {\nA.B {}\n}
match x {\nU.A {}\n}
arena k(%) {}
arena k(look(%)) {}
arena k(8) {\nlet z = %\n}
assert(%)
let x = %
for i in 0..1 {\nlet z = %\nappend(mut z.l, 1)\n}
END
} > "$folder/uses"
for literal in 'L{l: alloc_list(mut a, 1), n: 1}' 'S{s: alloc_filled(mut a, 1, 1), n: 1}' 'L{l: alloc_list(mut a, 1)}' 'L{l: l, n: 1}' \
    'V{l: alloc_list(mut a, 1), s: alloc_zeroed(mut a, 1), n: 1}' 'Zork{l: alloc_list(mut a, 1), n: 1}' 'L{l: alloc_list(mut a, 1), n: 1.5}'; do
    awk -v literal="$literal" -v head="$head" '{
        text = $0; gsub(/%/, literal, text)
        # 3.5: no literal without parentheses stands in front of a block.
        if (text ~ /^(if|for|arena) [^(]*[{].*[{][}]/ && text !~ /look\(/) next
        printf "fn q#(%s) {\\n%s\\n}\n", head, text
        printf "fn q#(%s) -> i64 {\\n%s\\nreturn 1\\n}\n", head, text
        if (text !~ /l\[|append\(mut l|s\[| l$| s$|l: l/)
            printf "export \"f_q#\" fn q#(a: mut Arena, x: mut L, y: mut S) -> L {\\n%s\\nreturn L{l: alloc_list(mut a, 1), n: 1}\\n}\n", text
    }' "$folder/uses"
done | functions fields_places 12 "$folder/before"

# Errors of syntax, each in a program of its own.
cat > "$folder/uses" << 'END'
let z = look(mut %)
change(mut (%))
append(mut %, 1)
append(mut %.l, 1)
defer change(mut %)
drop %
%
%.n
let z = move %
END
awk -v head="$head" '{
    gsub(/%/, "L{l: alloc_list(mut a, 1), n: 1}")
    printf "fn q#(%s) {\\n%s\\n}\n", head, $0
}' "$folder/uses" | functions fields_syntax 1 "$folder/before"

cat > "$folder/before" << 'END'
struct T {
    l: List[i64]
    s: []i64
    p: Pool[i64]
    z: []u8
    n: i64
}
fn give(a: mut Arena) -> i64 {
    return 1
}
fn both(t: mut T, n: i64) {}
export "f_start"
// Else a program without another export has an error, and no borrows are looked at.
export "f_used" fn used() {}
END
awk 'BEGIN {
    arenas = split("a b", arena, " ")
    numbers = split("1|give(mut a)|give(mut b)|t.l[give(mut a)]", number, "|")
    for (one = 1; one <= 16; one++) for (at = 0; at <= 5; at++) for (n = 1; n <= numbers; n++) {
        if (at == 0 && n > 1 || at > 0 && n == 1) continue
        for (k = 1; k <= 5; k++) e[k] = k == at ? number[n] : "1"
        m = one - 1
        for (k = 1; k <= 4; k++) { x[k] = arena[m % 2 + 1]; m = int(m / 2) }
        literal = "T{l: alloc_list(mut " x[1] ", " e[1] "), s: (alloc_filled(mut " x[2] ", 1, " e[2] ")), p: alloc_pool(mut " x[3] ", " e[3] "), z: ((alloc_zeroed(mut " x[4] ", " e[4] "))), n: " e[5] "}"
        print "fn q#(a: mut Arena, b: mut Arena, t: mut T) {\\nlet z = " literal "\\n}"
        print "fn q#(a: mut Arena, b: mut Arena, t: mut T) {\\nvar z = (" literal ")\\nboth(mut z, 1)\\n}"
        if (one == 1) {
            gsub(/mut b/, "mut a", literal)
            print "export \"f_q#\" fn q#(a: mut Arena, t: mut T) -> T {\\nreturn " literal "\\n}"
            print "export \"f_q#\" fn q#(a: mut Arena, t: mut T) -> T {\\nreturn (" literal ")\\n}"
        }
    }
    # In the value of a field, but not the whole of it.
    print "fn q#(a: mut Arena, t: mut T) {\\nlet z: []i64 = alloc_filled(mut a, 1, give(mut a))\\n}"
    print "fn q#(a: mut Arena, t: mut T) {\\nboth(mut t, t.l.len)\\n}"
    print "fn q#(a: mut Arena, t: mut T) {\\nboth(mut t, t.n)\\n}"
    print "fn q#(a: mut Arena, t: mut T) {\\nboth(mut t, t.s[0])\\n}"
}' | functions fields_arenas 15 "$folder/before"
rm "$folder/before" "$folder/uses" "$folder/taken"
