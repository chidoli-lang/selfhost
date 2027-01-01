#!/bin/sh
# Makes programs for test/compile_edge.sh in the folder that is given, as test/grids.sh does: the forms of section
# 37, each with each kind of value. Each function has one error at most (13.3).
#
#   grid_drop*     each kind of call, dropped, with a `?`, asked with `is` and matched, in a function with each result
#   grid_case*     `Ok` and the other cases, right and wrong, where a value of each type is expected
#   grid_top_*     the same in constant expressions
#   grid_run_*     programs that run: `?` and `is` with each kind of value and error
#   grid_places_*  each kind of operand of `is`, and what the block does with it (8.3, 9.3)
#   grid_borrows_* the same without errors of the first five phases (8.5, 8.7, 8.8)
set -eu
folder=$1
functions() { test/functions.sh "$folder" "$@"; }

cat > "$folder/before" << 'END'
struct Bad {
}
struct P {
    a: i64
    r: Result[i64]
}
struct T {
    a: i64
}
union U {
    A(i64)
    B
}
union Some2 {
    Some(i64)
    None
}
type D = distinct i64
fn n(a: i64) -> i64 {
    return a
}
fn n0() -> i64 {
    return 1
}
fn no() {}
fn no1(a: i64) {}
END
awk 'BEGIN {
    count = split("bool D T P U Some2 [2]i64 [2]Result[i64] Option[i64] Option[T] Option[Option[i64]] Result[i64] Result[bool] Result[T] Result[i64,bool] Result[bool,i64] Result[Option[i64],i64] Result[Result[i64],i64] Result[P,i64] Option[Result[i64]] Option[Option[Result[bool,i64]]] Option[P] Handle[i64] Bad zork Option[Bad] Option[zork] Result[Bad] Result[zork] Result[i64,Bad] Result[Bad,i64] Result[zork,Bad] str Result[str] Arena [2]Bad Option[Result[zork]]", type, " ")
    for (i = 1; i <= count; i++) printf "fn t%d() -> %s {\n    for {}\n}\n", i, type[i]
}' > "$folder/results"
# A wrong result is an error of its own, so there are few of them in one program.
{
    cat "$folder/before"
    awk '/^fn/ { keep = !/Bad|zork|str|Arena/ } keep' "$folder/results"
} > "$folder/right"
{
    cat "$folder/before"
    awk '/^fn/ { keep = /Bad|zork|str|Arena/ } keep' "$folder/results"
} > "$folder/wrong"

cat > "$folder/forms" << 'END'
%X
drop %X
defer %X
let y = %X
let y: Result[i64] = %X
match %X {\nOk {}\nErr(e) {\nprint(e + "a")\n}\n}
match %X {\nOk(v) {\nprint(v + "a")\n}\nErr(e) {}\n}
match %X {\nOk(v) {}\nErr {}\n}
match %X {\nSome(v) {}\nNone {}\n}
if %X is Some(v) {\nprint(v + "a")\n}
if %X is Some(v) {\nv = zeroed()\n}
if %X is Some(v) {\nlet z: bool = v\n}
if %X is None {\nprint("a" + 1)\n}
if %X is None {}
if %X is Some {\nprint("a" + 1)\n}
if %X is None(v) {\nprint(v + "a")\n}
if %X is Ok {}
if %X is Ok(v) {\nprint(v + "a")\n}
if %X is Err(v) {}
if %X is Zork(v) {\nprint(v + "a")\n}
if %X is U.A(v) {\nprint(v + "a")\n}
if %X is Zork.A(v) {}
if %X is U.B {}
if (%X) is Some(v) {}
if true {} else if %X is Some(v) {}
if true {} else if %X is None {\nprint(1.5 + "a")\n}
if true {} else if %X {} else {\nprint(1.5 + "a")\n}
END
cat > "$folder/questions" << 'END'
%X?
drop %X?
let y = %X?
let y: i64 = %X?
let y: bool = %X? + 1
let y: Bad = %X?
let y: zork = %X?
print(%X?)
print(n(%X?))
no1(%X?)
return %X?
let y = [%X?, 1.5]
let y = %X? == %X?
let y = Some(%X?)
let y: Result[bool] = Ok(%X?)
let y = T{a: %X?}
let y = select(true, %X?, 1.5)
if %X? is Some(v) {\nprint(v + "a")\n}
if %X? is None {}
if %X? {}
match %X? {\nSome(v) {}\nNone {}\n}
match %X? {\nOk {}\nErr(e) {}\n}
for i in 0..%X? {}
let y = (%X?).a
let y = -%X?
var y = 1\ny = %X?
var y = 1\ny += %X?
let y = (%X?)
let y = [1, 2][%X?]
END
{
    cat << 'END'
n(1)
n(1.5)
n(zork)
n()
n(1, 2)
n0()
no()
no(1)
no1(1.5)
zork()
zork(zork)
T(1)
D(1)
D("a")
U.A(1)
U.A("a")
U.B
U.C(1)
i64(1)
i64("a")
print(1)
print(zork)
assert(1)
zeroed()
filled(1)
copy(t1())
copy(t12())
copy(t3())
copy(1)
copy(zork)
select(true, 1, 2)
select(true, t12(), t12())
select(true, None, None)
select(true, Ok, Ok)
select(1, t9(), t9())
Some(1)
Some(t12())
Some(zork)
Some()
None(1)
None
Ok
Ok()
Ok(1)
Ok(1, 2)
Ok(zork)
Err(1)
Err()
Err(zork)
ok_or(t9(), 1)
ok_or(t12(), 1)
ok_or(t9(), zork)
checked_add(1, 2)
checked_add(1, "a")
wrapping_add(1, 2)
is_utf8("a")
saturating_add(1, 2)
main()
t9
END
    awk 'BEGIN { for (i = 1; i <= 23; i++) printf "t%d()\n", i; print "t9(1)"; print "t12(1)"; print "t13(zork)" }'
} > "$folder/calls"
awk 'BEGIN { for (i = 24; i <= 37; i++) printf "t%d()\n", i }' > "$folder/bad_calls"
# uses <file of calls> <file of forms> <results>, where `-` is no result
uses() {
    awk -v results="$3" 'BEGIN { count = split(results, result, " ") }
        NR == FNR { call[++calls] = $0; next }
        {
            # `None`, `Ok`, a case of a union and names are no calls: that is said before the checks (E2008, E2011).
            alone = /^(%X[?]?|drop %X[?]?|defer %X)$/
            for (c = 1; c <= calls; c++) {
                if (alone && call[c] !~ /^[a-zA-Z0-9_]+\(.*\)[?]?$/) continue
                for (r = 1; r <= count; r++) {
                    text = $0; gsub(/%X/, call[c], text)
                    kind = result[r] == "-" ? "" : " -> " result[r]
                    printf "fn q#(d: i64)%s {\\n%s\\n%s}\n", kind, text, (kind == "" ? "" : "for {}\\n")
                }
            }
        }' "$1" "$2"
}
{
    uses "$folder/calls" "$folder/forms" -
    uses "$folder/calls" "$folder/questions" "- i64 Option[i64] Result[i64] Result[bool] Result[i64,bool] Result[bool,i64]"
} | functions drop 19 "$folder/right"
{
    uses "$folder/bad_calls" "$folder/forms" -
    uses "$folder/bad_calls" "$folder/questions" "Option[i64] Result[i64] Result[i64,bool]"
} | functions dropbad 4 "$folder/wrong"
# A function with a wrong result.
grep ')$' "$folder/calls" | sed 's/$/?/' > "$folder/some"
printf '%s\n' '%X' 'drop %X' 'let y: bool = %X' 'if %X is Some(v) {\nprint(v + "a")\n}' > "$folder/few"
uses "$folder/some" "$folder/few" "Result[zork] Result[Bad,i64] Option[Bad] Result[i64,zork] zork" |
    functions dropresult 10 "$folder/right"

cat > "$folder/places" << 'END'
let y: %T = %E
var y: %T = zeroed()\ny = %E
var y: %T\ny = %E
var y: %T = zeroed()\nlet z = y == %E
var y: %T = zeroed()\nlet z = %E == y
v%N(%E)
r%N(%E)
m%N(%E)
m%N(mut %E)
let y = S%N{a: %E}
let y = V%N.A(%E)
let y: Option[%T] = Some(%E)
let y: Result[%T] = Err(%E)
let y: Result[%T, i64] = Ok(%E)
let y: [2]%T = [%E, %E]
let y: [2]%T = filled(%E)
let y: %T = copy(%E)
let y: %T = (%E)
let y: %T = -%E
let y: %T = select(true, %E, zeroed())
let y: %T = select(%E, %E, zeroed())
arena a(1000) {\nvar l: List[%T] = alloc_list(mut a, 1)\nappend(mut l, %E)\n}
arena a(1000) {\nvar l: Pool[%T] = alloc_pool(mut a, 1)\ndrop insert(mut l, %E)\n}
let y: Option[%T] = %E
let y: Result[%T] = %E
let y: Result[%T, bool] = %E
END
cat > "$folder/values" << 'END'
Ok
Ok()
Ok(1)
Ok(true)
Ok("a" + 1)
Ok(1, zork)
Ok(zork)
(Ok)
Err
Err()
Err(1)
Err(true)
Err(zork)
Err(Ok)
Ok(Ok)
None
None()
Some(1)
Some(Ok)
ok_or(None, 1)
ok_or(Some(1), 1)
ok_or(Some(1), zork)
ok_or(zork, Ok)
select(true, Ok, Err(1))
select(1, Ok, Ok)
[Ok, Ok]
Ok + 1
Ok == Ok
Ok.a
Ok.len
Ok[0]
Ok[zork]
not Ok
zeroed()
copy(Ok)
END
types='i64 bool Option[i64] Result[i64] Result[bool] Result[i64,i64] Result[i64,bool] Result[Option[i64],i64] Option[Result[i64]] [2]Result[i64] Result[Result[i64]] U T D'
wrong='zork Bad Result[zork] Result[Bad] Result[zork,i64] Result[i64,zork] Option[zork] str'
# cases <types> <file of places>: each value in each place for each type.
cases() {
    awk -v types="$1" 'BEGIN { count = split(types, type, " ") }
        NR == FNR { value[++values] = $0; next }
        {
            for (t = 1; t <= count; t++) for (v = 1; v <= values; v++) {
                # The syntax does not allow these.
                if (/mut %E/ && value[v] !~ /^(Ok|None)$/) continue
                if (/== %E|%E ==|-%E/ && value[v] ~ /==|^not/) continue
                text = $0; gsub(/%T/, type[t], text); gsub(/%N/, t, text); gsub(/%E/, value[v], text)
                print text
            }
        }' "$folder/values" "$2"
}
in_functions() {
    awk '{ printf "fn q#(d: i64) {\\n%s\\n}\n", $0 }'
}
# returned <types>
returned() {
    awk -v types="$1" 'BEGIN { count = split(types, type, " ") } {
        for (t = 1; t <= count; t++) printf "fn q#(d: i64) -> %s {\\nreturn %s\\n}\n", type[t], $0
    }' "$folder/values"
}
{
    cat "$folder/before"
    # Functions and types that take one of each.
    awk -v types="$types" 'BEGIN {
        count = split(types, type, " ")
        for (t = 1; t <= count; t++) {
            printf "fn v%d(a: %s) {}\nfn r%d(a: ref %s) {}\nfn m%d(a: mut %s) {}\n", t, type[t], t, type[t], t, type[t]
            printf "struct S%d {\n    a: %s\n}\nunion V%d {\n    A(%s)\n}\n", t, type[t], t, type[t]
        }
    }'
} > "$folder/head"
{ cases "$types" "$folder/places" | in_functions; returned "$types"; } | functions case 18 "$folder/head"
grep -v '%N' "$folder/places" > "$folder/few"
{ cases "$wrong" "$folder/few" | in_functions; returned "$wrong"; } | functions casebad 18 "$folder/before"
printf '%s\n' 'let q#: %T = %E' 'let q# = %E' 'let q#: Option[%T] = Some(%E)' 'let q#: [2]%T = [%E, %E]' > "$folder/few"
cases "$types $wrong" "$folder/few" | functions top 18 "$folder/before"

cat > "$folder/before" << 'END'
struct T {
    a: i64
    o: Option[i64]
}
struct E {
    o: Option[[3]i64]
    k: [2]Option[i64]
}
fn give(o: Option[i64]) -> Option[i64] {
    return o
}
fn both(o: mut Option[i64], n: i64) -> Option[i64] {
    return o
}
fn change(o: mut Option[i64]) {}
fn grow(l: mut List[Option[i64]]) {}
fn read(o: ref Option[i64]) -> i64 {
    return 1
}
fn big(o: ref Option[[3]i64]) -> Option[[3]i64] {
    return copy(o)
}
END
awk -v head='o: Option[i64], m: mut Option[i64], t: mut T, e: mut E, l: mut List[Option[i64]], p: mut Pool[Option[i64]], h: Handle[Option[i64]], b: mut Option[[3]i64], c: ref Option[[3]i64], i: i64' 'BEGIN {
    count = split("o|m|t.o|e.k[0]|e.k[i]|l[0]|l[i]|l[l.len - 1]|p.rows[0]|copy(b)|copy(c)|copy(e.o)|(o)|(copy(b))|give(o)|give(m)|big(b)|big(c)|both(mut m, 1)|both(mut m, read(m))|both(mut m, read(o))|both(mut l[0], l.len)|get(p, h)|get(p, handle_at(p, 0))|remove(mut p, h)|remove(mut p, handle_at(p, 0))|checked_add(i, 1)|give(give(m))|select(true, o, m)|select(true, o, both(mut m, 1))", right, "|")
    wrong = split("e.o|b|c|(b)|copy(o)|copy(e)|e|t|l|p|l.len|t.a|x|zork|(o == m)|give", value, "|")
    for (i = 1; i <= count; i++) value[wrong + i] = right[i]
    fine = split("|m = None|m = Some(1)\\nprint(1)|change(mut m)|t.o = None|e.k[0] = None|l[0] = None|append(mut l, None)|clear(mut l)|grow(mut l)|drop remove(mut p, h)|p.rows[0] = None|b = None|x = 1|var w: i64\\nprint(w)|print(x)|return|defer change(mut m)|defer clear(mut l)|for w in 0..l.len {\\nif l[w] is None {\\nclear(mut l)\\n}\\n}|if m is Some(w) {}|change(mut l[0])", block, "|")
    blocks = fine + split("v = 1|v = zeroed()|change(mut v)|change(mut o)|o = None|let v = 1|let o = 1|print(v)|if m is Some(v) {}|if m is Some(w) {\\nprint(v + w)\\n}|v += 1|print(v[0])", other, "|")
    for (b = fine + 1; b <= blocks; b++) block[b] = other[b - fine]
    after = split("|x = 1|print(x)|m = None", then, "|")
    for (i = 1; i <= wrong + count; i++) for (b = 1; b <= blocks; b++) for (a = 1; a <= after; a++) for (n = 0; n < 2; n++) {
        # What stands after it is only of interest beside what the block does with `x`.
        if (a > 1 && block[b] != "" && block[b] !~ /^(x = 1|return)$/) continue
        # An error of an earlier phase hides those of the flow and the borrows (13.3), so these are apart.
        printf "%s", (i > wrong && b <= fine ? "" : "early ")
        printf "fn q#(%s) {\\nvar x: i64\\nif %s is %s {\\n%s\\n}\\n%s\\n}\n", head, value[i], (n ? "None" : "Some(v)"), block[b], then[a]
    }
    # The ways out, and what is set after them.
    ways = split("return 1|x = 1|for {}|print(1)|break|continue|x = 1\\nbreak", way, "|")
    for (w = 1; w <= ways; w++) for (k = 1; k <= ways; k++) for (f = 1; f <= 4; f++) {
        first = f % 2 ? "if m is Some(v) {" : "if i == 1 {\\nprint(1)\\n} else if m is None {"
        open = f > 2 ? "for {\\n" : ""; end = f > 2 ? "\\n}" : ""
        printf "fn q#(%s) -> i64 {\\nvar x: i64\\n%s%s\\n%s\\n}\\n%s%s\\nreturn x\\n}\n", head, open, first, way[w], way[k], end
        printf "fn q#(%s) -> i64 {\\nvar x: i64\\n%s%s\\n%s\\n}\\n%s%s\\n}\n", head, open, first, way[w], way[k], end
    }
}' > "$folder/some"
sed -n 's/^early //p' "$folder/some" | functions places 19 "$folder/before"
sed '/^early /d' "$folder/some" | functions borrows 19 "$folder/before"

# Programs that run: a function for each two types of a value and an error, passed on in functions with other
# values and without one, and what `is` finds in an `Option` of the type, in each kind of place.
awk -v folder="$folder" "$(cat test/fresh.awk)"'
BEGIN {
    count = split("-|i64|bool|u8|f64|[3]u8|T|U|Option[i64]|Result[bool]|Result[u8,i64]|Option[T]|[2]Result[i64]", type, "|")
    split("-|-7|true|200|0.5|[1, 2, 3]|T{a: 9, b: 8, c: false}|U.A([5, 6])|Some(4)|Err(true)|Ok(3)|Some(T{a: 1, b: 2, c: true})|[Ok, Err(6)]", value, "|")
    split("-|print(x)|print(x)|print(x)|print(x)|print(x[0])\\nprint(x[2])|print(x.a)\\nprint(x.b)\\nprint(x.c)|match copy(x) {\\nU.A(v) {\\nprint(v[1])\\n}\\nU.B(v) {\\nprint(v)\\n}\\nU.C {\\nprint(\"C\")\\n}\\n}|if x is Some(v) {\\nprint(v)\\n}\\nif x is None {\\nprint(\"None\")\\n}|match x {\\nOk {\\nprint(\"fine\")\\n}\\nErr(v) {\\nprint(v)\\n}\\n}|match x {\\nOk(v) {\\nprint(v)\\n}\\nErr(v) {\\nprint(v)\\n}\\n}|if x is Some(v) {\\nprint(v.b)\\nprint(v.c)\\n}|for i in 0..2 {\\nmatch x[i] {\\nOk {\\nprint(i)\\n}\\nErr(v) {\\nprint(v)\\n}\\n}\\n}", show, "|")
    # Some versions of awk split at an LF too.
    for (t = 1; t <= count; t++) gsub(/\\n/, "\n", show[t])
    for (t = 1; t <= count; t++) for (e = 2; e <= count; e++) {
        file = folder "/grid_run_" t "_" e ".chi"
        fresh(file, folder)
        print "struct T {\na: u8\nb: i64\nc: bool\n}\nunion U {\nA([2]i32)\nB(bool)\nC\n}\nfn note(n: i64) -> i64 {\nprint(n)\nreturn n\n}\nfn say(n: ref str) {\nprint(n)\n}" > file
        for (i = 2; i <= count; i++) if (i == t || i == e) printf "fn show%d(x: ref %s) {\n%s\n}\n", i, type[i], show[i] > file
        # Only these need a `copy`, and it is an error for others (9.3).
        explicit = " 6 8 13 "
        one = index(explicit, " " t " ") ? "copy(%s)" : "%s"
        whole = index(explicit, " " t " ") || index(explicit, " " e " ") ? "copy(%s)" : "%s"
        made = t == 1 ? "Result[" type[e] "]" : "Result[" type[t] "," type[e] "]"
        fine = t == 1 ? "Ok" : "Ok(" value[t] ")"
        printf "let top: %s = %s\nlet wrong: %s = Err(%s)\n", made, fine, made, value[e] > file
        printf "fn first(n: i64) -> %s {\nprint(\"first\")\nif n %% 2 == 1 {\nreturn Err(%s)\n}\nreturn %s\n}\n", made, value[e], fine > file
        # The same value or none, and two others.
        # A `Result` in a `Result` cannot be dropped.
        lose = type[t] ~ /^Result/ ? "let y#u =" : "drop"
        for (u = 1; u <= 4; u++) {
            other = u == 1 ? "Result[" type[e] "]" : "Result[" (u == 2 ? "i64" : u == 3 ? "[3]u8" : "bool") "," type[e] "]"
            good = u == 1 ? "Ok" : u == 2 ? "Ok(note(5))" : u == 3 ? "Ok([1, 2, 3])" : "Ok(n == 0)"
            use = t == 1 ? "" : "let x = first(n / 2)?\nshow" t "(x)\n" lose " first(n / 4)?\n"
            if (t == 1) use = "first(n / 2)?\nfirst(n / 4)?\n"
            gsub(/#u/, "4", use)
            printf "fn pass%d(n: i64) -> %s {\ndefer say(\"out\")\n%sfor i in 0..2 {\ndefer say(\"loop\")\n%s first(n / 8 * i)?\n}\nreturn %s\n}\n", u, other, use, (t == 1 ? "" : lose == "drop" ? lose : "let y8 ="), good > file
        }
        print "fn main() {\nfor n in 0..16 {" > file
        for (u = 1; u <= 4; u++) printf "match pass%d(n) {\nOk%s\nErr(e) {\nshow%d(e)\n}\n}\n", u, (u == 1 ? " {\nprint(\"Ok\")\n}" : u == 3 ? "(v) {\nprint(v[1])\n}" : "(v) {\nprint(v)\n}"), e > file
        print "}" > file
        # Zero values, constants, elements and copies.
        printf "var all: [3]%s = zeroed()\nvar keep: %s = zeroed()\n", made, made > file
        printf "keep = " whole "\nall[1] = " whole "\nall[2] = " whole "\nall[1] = " whole "\nfor i in 0..3 {\nmatch " whole " {\n", "top", "wrong", "all[1]", "keep", "all[i]" > file
        # The zero value of a type with a value has the zero of it, which is right for each type.
        printf "Ok%s\nErr(e) {\nshow%d(e)\n}\n}\n}\n", (t == 1 ? " {\nprint(\"Ok\")\n}" : "(v) {\nshow" t "(v)\n}"), e > file
        if (t > 1) {
            printf "var o: Option[%s] = Some(%s)\nvar many: [2]Option[%s] = [None, Some(%s)]\n", type[t], value[t], type[t], value[t] > file
            printf "if " sprintf(one, "o") " is Some(x) {\no = None\nshow%d(x)\nif " sprintf(one, "o") " is Some(x2) {\nprint(\"wrong\")\n}\n}\n", t > file
            printf "for i in 0..2 {\ndefer say(\"next\")\nif " sprintf(one, "many[note(i)]") " is Some(x) {\nmany[i] = None\nshow%d(x)\ncontinue\n}\nprint(\"none\")\n}\n", t > file
            if (type[t] !~ /Result/) print "if " sprintf(one, "o") " is None {\nprint(\"gone\")\n}\nif true {\nprint(1)\n} else if " sprintf(one, "o") " is None {\nprint(2)\n}\nif false {\nprint(1)\n} else if " sprintf(one, "many[1]") " is None {\nprint(2)\n}" > file
        }
        print "}" > file
        close(file)
    }
}'
for name in before results wrong right forms questions calls bad_calls some few places values head; do
    rm "${folder:?}/${name:?}"
done
