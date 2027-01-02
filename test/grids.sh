#!/bin/sh
# Makes programs for test/compile_edge.sh in the folder that is given: grids of small forms, each kind of value
# in each use. Each function has one error at most (13.3), and no program more than the 20 that are reported.
#
#   grid_types_*   each type, known or not, in each place where a type is written (5.10)
#   grid_uses_*    a parameter of each type in each expression and statement (sections 6, 9, 10, 20)
#   grid_pairs_*   a place that is passed with `mut` while another one is read or passed (8.7)
#   grid_within_*  an error, a name in doubt or only an unknown type deep inside of calls and literals (17.2)
#   grid_calls_*   each built-in function and operator with one operand that is unknown, in doubt or wrong (13.3)
#   grid_unknown_*, grid_lengths_* literals with an error in them, and values of which only a length or a size is unknown (13.3)
#   grid_loops_*   what changes a list or a pool in a loop over it, and what does not (8.8)
set -eu
folder=$1

functions() { test/functions.sh "$folder" "$@"; }

cat > "$folder/before" << 'END'
struct Bad {
}
fn i32() {}
let k = zork
struct W {
    p: Pool[i64]
}
END
awk 'BEGIN {
    count = split("%|List[%]|[]%|Pool[%]|Handle[%]|Option[%]|Option[List[%]]|List[[]%]|Pool[Pool[%]]|Handle[Pool[%]]|[2]Pool[%]|[k]List[%]|Result[%, Pool[%]]|[]Handle[%]|Pool[[k]%]", form, "|")
    elements = split("i64 Bad i32 str Arena W", element, " ")
    places = split("fn q#(a: %) {}|fn q#(a: ref %) {}|fn q#(a: mut %) {}|fn q#() -> % {\\nfor {}\\n}|fn q#() {\\nvar a: %\\n}|struct Q# {\\na: %\\n}|union Q# {\\nA(%)\\n}|type Q# = distinct %|let q#: % = zeroed()", place, "|")
    for (p = 1; p <= places; p++) for (f = 1; f <= count; f++) for (e = 1; e <= elements; e++) {
        # With two wrong types in one declaration, both compilers report the same one.
        type = form[f]; gsub(/%/, element[e], type)
        text = place[p]; gsub(/%/, type, text); print text
    }
}' | functions types 17 "$folder/before"

cat > "$folder/before" << 'END'
let bad: i64 = zork
struct S {
    f: Zork
}
struct T {
    f: i64
}
struct P {
    x: i64
}
fn good(a: i64) -> i64 {
    return a
}
fn h(a: ref str) -> i64 {
    return 1
}
type D = distinct i64
fn make() -> S {
    for {}
}
END
awk 'BEGIN {
    inner = split("bad|zork|s.f|t.f|select(bad == 1, a, a)|select(s.f == 1, a, a)|(bad)|-bad|1 + bad|i64(bad)|u[bad]|u[zork]|P{x: bad}|P{x: bad}.x|P{x: a}.y|[bad][0]|copy(bad)|checked_add(a, bad)|Some(bad)|min(a, bad)|gone(a)|1.5|h(bad)|1 / 0|v|a << bad|ok_or(Some(bad), 1)|i64(s.f)|s.f == 1|a << s.f|s.f << a|u[s.f]|v[s.f]|copy(s.f)|-s.f|not s.f|a + s.f|P{x: s.f}.x|[s.f][0]|min(a, s.f)|Some(s.f)|checked_add(a, s.f)|ok_or(Some(a), s.f)|ok_or(Some(s.f), a)|select(true, a, s.f)|select(true, s.f, a)|make()|u[make()]|i64(make())|good(make())|make()[0]|make().x|u[zeroed()]|filled(s.f)|u[s.f].x|wrapping_add(s.f, a)|is_utf8(s.f)|u[a][s.f]|w[s.f]|w[s.f].x|D(s.f)|D(a)|i64(D(s.f))|a == s.f|s.f == s.f|b and s.f|s.f or b|wrapping_shl(a, s.f)|wrapping_shl(s.f, 1)|wrapping_neg(s.f)|bool(s.f)|str(s.f)|f32(s.f)", value, "|")
    outer = split("%|good(%)|good(good(%))|good(%) + a|a + good(%)|good(good(%)) + 1.5|-good(%)|i64(good(%))|good(i64(%))|select(true, a, good(%))|select(good(%) == 1, a, a)|good(select(good(%) == 1, a, a))|P{x: good(%)}.x|P{x: good(%)}|Some(good(%))|u[good(%)]|good(P{x: %}.x)|good(u[%])|[good(%)]|copy(good(%))|good(%).x|good(%)[0]|good(%, 1)|min(good(%), a)", around, "|")
    uses = split("let x: str = %|let x: i64 = %|let x = %|print(%)|if % {}", use, "|")
    for (o = 1; o <= outer; o++) for (i = 1; i <= inner; i++) for (u = 1; u <= uses; u++) {
        # 3.5.
        if (use[u] ~ /^if/ && (around[o] value[i]) ~ /P[{]/) continue
        text = around[o]; sub(/%/, value[i], text)
        line = use[u]; sub(/%/, text, line)
        print "fn q#(s: S, t: T, a: i64, u: [2]i64, v: [bad]i64, w: [2]P, b: bool) {\\n" line "\\n}"
    }
}' | functions within 17 "$folder/before"

# What is unknown is only a length or a size, or the error is in a literal (13.3).
cat > "$folder/before" << 'END'
let n = zork
struct Wrong {
    a: Zork
}
struct Whole {
    x: Wrong
}
struct One {
    x: i64
}
struct Outer {
    one: One
    y: i64
}
union Half {
    A(Wrong)
    B
    C(One)
}
let short = [1, [2]]
let open2: [n]i64 = zeroed()
fn good(a: i64) -> i64 {
    return a
}
fn many(a: ref []i64) -> i64 {
    return a.len
}
fn maybe(a: Option[i64]) -> i64 {
    return 1
}
fn one(a: One) -> One {
    return a
}
fn val(h: Handle[i64], a: i64) -> Handle[i64] {
    return h
}
type D = distinct i64
END
values='open|copy(open)|Some(copy(open))|[copy(open)]|h|copy(h)|half|Some(half)|[half]|hm|Some(hm)|arr|copy(arr)|whole|[whole]|Whole{x: w}|Half.A(w)|Half.B|Half.C(1)|Half.C(One{x: 1})|Half.C(One{x: true})|Half.C(1, 2)|Half.Z|Half.C|[1, [2]]|[1, true]|[true, zork]|[One{}]|One{}|One{x: true}|One{x: zork}|One{x: 1}|Outer{one: One{}, y: 1}|Outer{one: One{x: 1}}|Outer{one: One{x: 1}, y: true}|[[1], [1, 2]]|[]|None|Some(1)|Some(true)|Some(zork)|Ok(1)|Err(n)|ok_or(Some(1), 2)|ok_or(1, 2)|ok_or(None, 1)|filled(1)|filled(true)|zeroed()|short|open2|copy(open2)|checked_add(1, open[0])|checked_add(1, 2)|checked_add(1, true)|good(1, 2)|good(true)|1 / 0|open[0]|arr[0]|(open)|one(One{})|one(One{x: 1})|select(true, open, open)|select(true, half, half)|select(true, None, Some(1))|select(true, 1, true)|many(open)|many([1, n])|many([1, true])|[zeroed()]|Some(None)|Some([1, true])|copy(one(One{}))|copy(1)|wrapping_shl(1, n)|wrapping_shl(true, n)|1 << n|true << n|One{x: [1]}|One{x: 1 + true}|One{x: -true}|One{x: One{x: 1}}|Outer{one: 1}|Outer{one: One{x: true}}|[One{x: 1}, 1]|[1, One{x: true}]|[One{x: 1}, Outer{one: 1}]|[[1], [One{x: true}]]|Half.C(true)|[Half.B, 1]|[Half.C(1)]|One{x: None}|One{x: Some(1)}|One{x: 1 / 0}|One{x: u8(true)}|(One{x: true})|[(One{x: true})]|One{x: true}.x|One{x: true}[0]|-One{x: true}|One{x: true} == 1|Some(One{x: true})|[Some(One{x: true})]'
awk -v values="$values" 'BEGIN {
    count = split(values, value, "|")
    places = split("let x = #;let y: str = x|let x: bool = #|let x: i64 = #|let x: [2]i64 = #|let x: [n]i64 = #|let x: Option[i64] = #|let x: One = #|let x: Whole = #|let x: Half = #|let x: Wrong = #|let x = Some(#);let y: bool = x|let x = [#];let y: bool = x|let x = [1, #];let y: bool = x|let x = [#, true]|let x: Option[[n]i64] = Some(#)|let x = Whole{x: #};let y: bool = x|let x = Half.A(#);let y: bool = x|let x = Half.C(#);let y: bool = x|let x = One{x: #};let y: bool = x|let x = Outer{one: #, y: 1};let y: bool = x|let x: bool = good(#)|let x: bool = many(#)|let x: bool = maybe(#)|let x: bool = one(#)|let x = copy(#);let y: bool = x|let x = (#).x;let y: bool = x|let x = (#)[0];let y: bool = x|let x = (#).len;let y: bool = x|let x = (#)?|let x: bool = (#) == 1|let x = -(#);let y: bool = x|let x = not (#);let y: str = x|print(#)|let x: bool = select(true, #, 1)|let x: bool = select(#, 1, 2)|let x: str = filled(#)|let x: [3]i64 = filled(#)|match (#) {;None {};Some(p) {;let z: bool = p;};}|match (#) {;Half.A(p) {;let z: bool = p;};Half.B {};Half.C(q) {;let z: bool = q;};}|for i in 0..(#) {};let z: bool = 1|drop #;let z: bool = 1|return #|if (#) is Some(p) {;let z: bool = p;}|open = #|arr[0] = #|a += #", place, "|")
    for (p = 1; p <= places; p++) for (v = 1; v <= count; v++) {
        # Only a call can stand after `drop`.
        if (place[p] ~ /^drop/ && value[v] !~ /^[a-z_]+\(.*\)$/) continue
        text = place[p]; gsub(/#/, value[v], text); gsub(/;/, "\\n", text)
        print "fn q#(w: Wrong, half: Option[Half], whole: Whole, hm: Half) -> i64 {\\nvar a = 1\\nvar open: [n]i64 = zeroed()\\nvar h: Option[[n]i64] = None\\nvar arr: [2]Half = zeroed()\\n" text "\\nreturn a\\n}"
    }
}' | functions unknown 15 "$folder/before"
# A call of each built-in function and each operator, with one operand that is unknown, in doubt or wrong, one with each
# place for it: `@` and a letter for a right one.
cat > "$folder/calls" << 'END'
print(@a)
assert(@c)
select(@c, @a, @a)
wrapping_neg(@a)
wrapping_shl(@a, @u)
wrapping_add(@a, @a)
saturating_sub(@a, @a)
checked_mul(@a, @a)
copy(@a)
Some(@a)
Ok(@a)
Err(@a)
ok_or(@o, @a)
filled(@a)
alloc_filled(mut m, @a, @a)
alloc_zeroed(mut m, @a)
alloc_list(mut m, @a)
alloc_pool(mut m, @a)
copy_string(mut m, @t)
is_utf8(@b)
append(mut l, @a)
append(mut @l, 1)
clear(mut @l)
clear(mut @p)
insert(mut p, @a)
insert(mut @p, 1)
get(p, @h)
get(@p, h)
set(mut p, @h, 1)
set(mut p, h, @a)
set(mut @p, h, 1)
remove(mut p, @h)
remove(mut @p, h)
handle_at(p, @a)
handle_at(@p, 1)
i64(@i)
bool(@c)
f64(@a)
D(@a)
i64(@d)
val(@h, @a)
many(@s)
-@a
not @c
@a + @a
@a == @a
@h == @h
@a < @a
@c and @c
@c or @c
@a << @u
@s >> @u
@a & @a
@s[@a]
@l[@a]
@p[@h]
@p.rows[@a]
@s.len
@t[@a]
@t == @t
[@a, @a]
(@a)
END
awk 'BEGIN { count = split("w|w.n|half|zork|[1, true]|(c + 1)|None|(w)|Half.Z|n|open|hm", value, "|") }
    function with(text, which, what,    made, seen, name) {
        seen = 0
        while (match(text, /@[a-z]/)) {
            name = substr(text, RSTART + 1, 1)
            made = made substr(text, 1, RSTART - 1) (++seen == which ? what : name)
            text = substr(text, RSTART + 2)
        }
        return made text
    }
    function before_place(text, which,    k) {
        for (k = 1; k < which; k++) sub(/@/, "", text)
        return substr(text, index(text, "@") - 4, 4) == "mut "
    }
    function write(text) {
        print "fn q#(w: Wrong, half: Option[Half], hm: Half, a: i64, c: bool, u: u8, i: i32, d: D, o: Option[i64], t: ref str, b: ref []u8, h: Handle[i64], m: mut Arena, l: mut List[i64], p: mut Pool[i64], s: mut []i64) {\\nvar open: [n]i64 = zeroed()\\n" text "\\n}"
    }
    {
        places = gsub(/@/, "@")
        for (k = 1; k <= places; k++) for (v = 1; v <= count; v++) {
            # After `mut` there can only be a place.
            if (before_place($0, k) && value[v] !~ /^[a-z.]+$/) continue
            call = with($0, k, value[v])
            write("let q = " call "\\nprint(q.zz)")
            write("let q: One = " call)
            if ($0 ~ /^(print|assert|append|clear|set|remove)/) write(call)
        }
    }' "$folder/calls" | functions calls 14 "$folder/before"
awk -v values="$values" 'BEGIN {
    count = split(values, value, "|")
    # The same as constants and as lengths.
    for (v = 1; v <= count; v++) {
        text = value[v]
        if (text ~ /open[^2]|open$|half|whole|hm|arr|w[)}]|^h$|copy\(h/) continue
        print "let q# = " text
        print "let q#: bool = " text
        print "let q# = [" text "]"
        print "fn q#(a: [" text "]i64) {}"
        print "let r# = " text "\\nfn q#(a: [r#]i64) {}\\nfn t#() {\\nq#()\\n}"
        print "let r# = [" text "]\\nfn q#() {\\nlet y: str = r#\\n}"
    }
}' | functions lengths 6 "$folder/before"

cat > "$folder/before" << 'END'
struct Bad {
}
let n = 2
fn n() {}
struct Holds {
    a: Bad
    c: i64
}
struct P {
    a: i64
    b: u8
}
struct W {
    p: Pool[i64]
    q: Pool[P]
    n: i64
}
struct V {
    p: Pool[Bad]
    q: Pool[Holds]
    n: i64
}
struct N {
    l: List[i64]
    s: [][n]i64
    n: i64
    b: List[Bad]
    h: []Holds
}
fn total(s: ref []i64) -> i64 {
    return s.len
}
fn change(s: mut []i64) {}
fn bads(s: ref []Bad) {}
fn mbads(s: mut []Bad) {}
fn two(s: ref [][n]i64) {}
fn text(s: ref str) {}
fn lst(l: mut List[i64]) {}
fn pol(p: mut Pool[i64]) {}
fn rpol(p: ref Pool[Bad]) {}
fn wor(w: mut W) {}
fn val(h: Handle[i64], x: i64) -> Handle[i64] {
    return h
}
fn vbad(h: Handle[Bad]) -> Bad {
    for {}
}
fn mb(h: mut Bad) {}
END
cat > "$folder/uses" << 'END'
print(%X)
print(%X.len + 1.5)
print(%X.rows)
print(%X.rows.len + 1.5)
print(%X[0])
print(%X[1.5])
print(%X[vbad(zeroed())])
print(%X.rows[1.5])
print(%X[0] + "a")
print(%X.rows[0] + "a")
let y = %X
let y: i64 = %X
let y: Bad = %X
let y: %T = %X
let y = copy(%X)
let y: i64 = copy(%X)
let y = %X.rows
%X = %X
%X = 1.5
%X[0] = 1.5
%X[0] = %X[1]
%X[0] = copy(%X[0])
%X.rows[0] = 1.5
%X[0] += 1.5
append(mut %X, 1.5)
append(mut %X, %X[0])
append(mut %X, zeroed())
append(%X, 1.5)
clear(mut %X)
clear(%X)
let y = insert(mut %X, 1.5)
let y: i64 = insert(mut %X, zeroed())
let y = insert(mut %X, vbad(zeroed()))
let y = get(%X, 1.5)
let y = get(%X, zeroed())
let y: i64 = get(%X, zeroed())
let y = get(%X, vbad(zeroed()))
let y = get(%X, None)
let y = set(mut %X, 1.5, "a")
let y = set(mut %X, zeroed(), zeroed())
let y: Bad = set(mut %X, zeroed(), "a")
let y = remove(mut %X, "a")
let y = remove(%X, "a")
let y = handle_at(%X, 1.5)
let y: i64 = handle_at(%X, 0)
let y: Bad = handle_at(%X, "a")
let y: %T = handle_at(%X, 0)
total(%X)
let y = total(%X)
let y = total(%X.rows)
change(mut %X)
change(mut %X.rows)
bads(%X)
bads(%X.rows)
mbads(mut %X)
mbads(mut %X.rows)
two(%X)
text(%X)
lst(mut %X)
pol(mut %X)
rpol(%X)
wor(mut %X)
let y = val(%X, 1.5)
let y = vbad(%X)
mb(mut %X)
mb(mut %X[0])
mb(%X)
let y = %X == %X
let y = %X == zeroed()
let y = zeroed() == %X
let y = %X == 1.5
let y = 1.5 == %X
let y = %X[0] == %X[0]
let y = %X < %X
let y = %X + %X
let y = -%X
let y = not %X
let y = [%X, 1.5]
let y = [%X]
let y: [2]%T = [%X, %X]
let y: []i64 = [%X]
let y = Some(%X)
let y: Option[%T] = Some(%X)
let y: Option[Bad] = Some(%X)
let y = ok_or(%X, 1)
let y: Result[%T, i64] = Ok(%X)
let y = select(true, %X, %X)
let y: %T = select(1, %X, %X)
let y = select(true, %X, 1.5)
match %X {\nA {}\n}
match %X {\nSome(z) {\nprint(z + "a")\n}\nNone {}\n}
match %X[0] {\nSome(z) {\nprint(z + "a")\n}\n}
match get(%X, zeroed()) {\nSome(z) {\nprint(z + "a")\n}\nNone {}\n}
match remove(mut %X, zeroed()) {\nSome(z) {\nmb(mut z)\n}\nNone {}\n}
return %X
let y: []%T = alloc_filled(mut a, 1, %X)
let y = alloc_filled(mut a, 1, %X)
let y = alloc_filled(mut a, %X, 1)
let y: []%T = alloc_zeroed(mut a, %X)
let y: List[%T] = alloc_list(mut a, "a")
let y: Pool[%T] = alloc_pool(mut a, "a")
let y: %T = alloc_zeroed(mut a, "a")
let y: %T = alloc_filled(mut a, "a", 1.5)
let y: %T = alloc_list(mut a, "a")
let y: %T = alloc_pool(mut a, "a")
let y: %T = alloc_zeroed(a, "a")
let y: %T = zeroed()
let y: %T = filled(1.5)
let y: %T = [1.5, "a"]
let y: %T = None
let y: %T = Some("a")
let y: %T
let y = alloc_filled(mut %X, 1, 1)
let y = copy_string(mut a, %X)
let y = copy_string(mut %X, "a")
let y = is_utf8(%X)
let y = is_utf8(%X.rows)
for i in 0..%X {}
for i in 0..%X.len {\nprint(i + 1.5)\n}
if %X {}
arena b(%X) {}
print(%X.p.rows[0] + "a")
print(%X.q.rows[0].a + "a")
let y = %X.p
let y = insert(mut %X.p, 1.5)
let y = insert(mut %X.q, 1.5)
let y = get(%X.q, "a")
let y = %X.p.len
let y = %X.a
let y = %X[0].a + "a"
let y = %X[0].c + "a"
let y = %X.rows[0].c + "a"
%X.rows[0].c = "a"
%X[0].zork = 1
%X.p = %X.p
let y = val(%X[0], 1.5)
let y = val(handle_at(%X, 0), 1.5)
let y = vbad(insert(mut %X, zeroed()))
let y = %X?
let y = get(%X, zeroed())?
defer append(mut %X, "a")
defer clear(mut %X)
let y = i64(%X)
let y = P{a: %X, b: 1.5}
let y = W{p: %X, q: alloc_pool(mut a, 1), n: 1.5}
let y = W{p: alloc_pool(mut %X, 1), q: alloc_pool(mut a, "a"), n: 1}
let y = V{p: alloc_pool(mut a, "a"), q: alloc_pool(mut a, 1), n: 1}
let y = V{p: %X, q: alloc_pool(mut a, 1), n: 1.5}
let y: V = zeroed()
let y = checked_add(%X, 1.5)
assert(%X)
let y = %X.rows == %X.rows
let y = %X[0][0] + "a"
let y = %X[0][1.5]
let y = %X.len.a
let y = -%X.rows.len + "a"
END
for type in '[]i64' '[][n]i64' 'List[P]' 'List[Bad]' 'Pool[i64]' 'Pool[Holds]' 'Handle[i64]' 'Handle[Bad]' W V 'Option[Handle[i64]]' Arena str; do
    for mode in ref mut; do
        awk -v type="$type" -v mode=$mode '{
            gsub(/%X/, "x"); gsub(/%T/, type)
            printf "fn q#(x: %s %s, a: mut Arena) -> i64 {\\n%s\\nreturn 0\\n}\n", mode, type, $0
        }' "$folder/uses"
    done
done > "$folder/all"
# The same with a field of a struct as the place. It does all that a parameter of its type does (38.3).
for field in 'l:List[i64]' 's:[][n]i64' 'b:List[Bad]' 'h:[]Holds' 'n:i64' ':N'; do
    for mode in ref mut; do
        awk -v field="$field" -v mode=$mode '{
            split(field, part, ":"); place = part[1] == "" ? "x" : "x." part[1]
            gsub(/%X/, place); gsub(/%T/, part[2])
            printf "fn q#(x: %s N, a: mut Arena) -> i64 {\\n%s\\nreturn 0\\n}\n", mode, $0
        }' "$folder/uses"
    done
done >> "$folder/all"
functions uses 16 "$folder/before" < "$folder/all"

{
    cat << 'END'
struct P {
    a: i64
    h: Handle[P]
    v: [3]i64
}
struct W {
    p: Pool[P]
    q: Pool[i64]
    n: i64
    l: List[i64]
    s: []i64
}
fn give(a: mut Arena, n: i64) -> i64 {
    return n
}
END
    # A function for each two types of arguments.
    awk 'BEGIN {
        types = split("i64 P [3]i64 []i64 List[i64] Pool[i64] Pool[P] W Arena Handle[P]", type, " ")
        for (i = 1; i <= types; i++) for (k = 1; k <= types; k++) {
            printf "fn r%d_%d(x: mut %s, y: ref %s) {}\n", i, k, type[i], type[k]
            printf "fn m%d_%d(x: mut %s, y: mut %s) {}\n", i, k, type[i], type[k]
        }
    }' | grep -v 'ref Arena'
} > "$folder/before"
head='w: mut W, l: mut List[i64], q: mut Pool[i64], s: mut []i64, a: mut Arena, i: i64'
awk -v head="$head" 'BEGIN {
    # The number of the type of each place, as above.
    count = split("n:1 w.n:1 l[0]:1 l[1]:1 l[i]:1 s[i]:1 q.rows[0]:1 q.rows[i]:1 w.q.rows[1]:1 w.p.rows[0].a:1 w.p.rows[1].a:1 w.p.rows[i].v[0]:1 x.a:1 x.v[1]:1 x:2 w.p.rows[0]:2 w.p.rows[i]:2 x.v:3 w.p.rows[i].v:3 s:4 l:4 x.v:4 q.rows:4 w.q.rows:4 l:5 q:6 w.q:6 w.p:7 w:8 a:9 w.l[0]:1 w.s[i]:1 w.l:5 w.s:4 w.l:4 x.h:10 w.p.rows[i].h:10", place, " ")
    for (i = 1; i <= count; i++) for (k = 1; k <= count; k++) {
        split(place[i], one, ":"); split(place[k], other, ":")
        start = "fn q#(" head ") {\\nvar n = 1\\nvar x: P = zeroed()\\n"
        if (other[2] != 9) printf "%sr%d_%d(mut %s, %s)\\n}\n", start, one[2], other[2], one[1], other[1]
        if (i < k) printf "%sm%d_%d(mut %s, mut %s)\\n}\n", start, one[2], other[2], one[1], other[1]
    }
    reads = split("1|i|n|l.len|l[0]|l[i]|s[0]|q.rows.len|q.rows[0]|w.q.rows.len|w.q.rows[i]|w.p.rows[0].a|w.l.len|w.l[0]|w.s[i]|w.n|x.a|give(mut a, 1)", read, "|")
    calls = split("append(mut l, %)|let z = insert(mut q, %)|let z = insert(mut w.q, %)|let z = set(mut q, handle_at(w.q, %), 1)|let z = remove(mut w.q, handle_at(q, %))|let z = remove(mut q, handle_at(q, %))|let z = get(w.q, handle_at(w.q, %))|let z = remove(mut w.p, w.p.rows[%].h)|let z: []i64 = alloc_filled(mut a, %, %)|let z = W{p: alloc_pool(mut a, %), q: alloc_pool(mut a, %), n: %, l: alloc_list(mut a, %), s: alloc_filled(mut a, %, %)}|append(mut w.l, %)|w.l[%] += 1|w.s[%] = %|defer append(mut w.l, %)|let z: Pool[u8] = alloc_pool(mut a, %)|l[%] += give(mut a, l[%])|r1_4(mut l[%], q.rows)|print(give(mut a, %) + %)|defer append(mut l, %)", call, "|")
    for (i = 1; i <= calls; i++) for (k = 1; k <= reads; k++) {
        text = call[i]; gsub(/%/, read[k], text)
        printf "fn q#(%s) {\\nvar n = 1\\nvar x: P = zeroed()\\n%s\\n}\n", head, text
    }
}' | functions pairs 20 "$folder/before"
awk -v head="$head" 'BEGIN {
    ends = split("l.len|(l.len)|l.len - 1|q.rows.len|w.q.rows.len|(w.q.rows).len|w.p.rows.len|w.p.rows[0].v.len|s.len|w.n|l[0]|l.len + q.rows.len|give(mut a, l.len)|w.l.len|w.s.len|w.l[0]|3", end, "|")
    calls = split("append(mut l, 1)|clear(mut l)|defer clear(mut l)|r5_1(mut l, i)|r4_1(mut l, i)|r1_1(mut l[0], i)|l[0] = 1|let z = insert(mut q, 1)|let z = remove(mut q, zeroed())|let z = set(mut q, zeroed(), 1)|r4_1(mut q.rows, i)|let z = remove(mut w.q, zeroed())|let z = insert(mut w.p, zeroed())|r6_1(mut w.q, i)|r8_1(mut w, i)|r1_1(mut w.p.rows[0].a, i)|w.p.rows[0] = zeroed()|let z = give(mut a, 1)|append(mut w.l, 1)|clear(mut w.l)|r5_1(mut w.l, i)|w.l[0] = 1|w.s[0] = 1", call, "|")
    for (i = 1; i <= ends; i++) for (k = 1; k <= calls; k++) {
        printf "fn q#(%s) {\\nfor j in 0..%s {\\n%s\\n}\\n}\n", head, end[i], call[k]
        printf "fn q#(%s) {\\nfor j in 0..%s {}\\n%s\\n}\n", head, end[i], call[k]
        if (k % 4 == 1) {
            printf "fn q#(%s) {\\nfor j in 0..2 {\\nfor g in 0..%s {\\nif g == 1 {\\n%s\\n}\\n}\\n}\\n}\n", head, end[i], call[k]
            printf "fn q#(%s) {\\nfor j in 0..%s {\\nfor g in 0..%s {}\\n%s\\n}\\n}\n", head, end[i], end[i], call[k]
            printf "fn q#(%s) {\\nfor j in %s..5 {\\n%s\\n}\\n}\n", head, end[i], call[k]
        }
    }
}' | functions loops 20 "$folder/before"
rm "$folder/before" "$folder/uses" "$folder/all"
