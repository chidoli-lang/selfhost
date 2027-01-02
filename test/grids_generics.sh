#!/bin/sh
# Makes programs with generic declarations for test/compile_edge.sh in the folder that is given, as test/grids.sh does
# (section 24). Each function has one statement and one error at most (13.3).
#
#   grid_generic_calls_*     each form of a parameter type with each kind of argument, whose type settles the type parameter
#   grid_generic_pairs_*     two arguments for one type parameter, in both orders
#   grid_generic_results_*   calls, literals and cases where a type is expected
#   grid_generic_places_*    the name of a generic declaration, and a type parameter, in each place where a name can stand
#   grid_generic_bodies_*    what a body does with a value of a type parameter, and of types with one in them
#   grid_generic_patterns_*  a value of each type against each pattern, with a use of its payload, and fields of each type
#   grid_generic_heads_*     lists of type parameters, for each kind of declaration
#   grid_generic_types_*     types with types in brackets, in each place where a type is written
#   grid_generic_unsure_*    values of types in which a length is not known, where types are compared or settled
#   phase_*          pairs of the errors that are only looked for in the uses (24.6, 24.7), in both orders
set -eu
LC_ALL=C
export LC_ALL
folder=$1
here=$(cd "$(dirname "$0")" && pwd)
parts=$(mktemp -d)
trap 'rm -rf "${parts:?}"' EXIT

# All pairs of a line of $1 and one of $2 (test/pairs.awk).
pairs() {
    TEMPLATE=$3 awk -f "$here/pairs.awk" "$1" "$2"
}

cat > "$parts/head" << 'END'
struct Box[T] {
    v: T
}
struct Pair[A, B] {
    a: A
    b: B
}
struct Ghost[T] {
    n: i32
}
union Tree[T] {
    Leaf
    Node(T)
    Two(Pair[T, i64])
    Deep(Box[Option[T]])
}
union Flat[T] {
    One(T)
    Zero
}
struct Bag[T] {
    items: Pool[T]
}
struct Col[T] {
    items: List[T]
    part: []T
}
struct Plain {
    v: i32
}
union Color {
    Red
    Blue(i32)
}
type Dist = distinct i32
let bad: i64 = zork
fn id[T](a: T) -> T {
    return copy(a)
}
fn same[T](a: T, b: T) {}
fn two[A, B](a: A, b: B) -> A {
    return copy(a)
}
END

cat > "$parts/forms" << 'END'
T
Option[T]
Result[T, i32]
Result[i32, T]
Result[T]
[3]T
Box[T]
Pair[T, T]
Pair[T, i32]
Tree[T]
Handle[T]
Ghost[T]
Option[Box[T]]
Option[Option[T]]
[2][3]T
ref T
ref []T
ref [3]T
ref Box[T]
ref List[T]
ref Pool[T]
ref Option[T]
ref Bag[T]
ref Col[T]
ref Tree[T]
mut T
mut []T
mut [3]T
mut Box[T]
mut List[T]
mut Pool[T]
mut Bag[T]
mut Col[T]
mut Option[T]
ref []Box[T]
ref []Option[T]
ref []Handle[T]
END

# Values that are also used where they are not arguments.
cat > "$parts/values" << 'END'
1
1.5
300
true
"s"
'a'
None
Some(1)
Some(x)
Ok(1)
Err(1)
[]
[1, 2, 3]
[x, x, x]
zeroed()
Box{v: 1}
Box{v: x}
Box{v: None}
Tree.Leaf
Tree.Node(1)
x
b
y
s
bx
arr
sl
ls
op
zork
bad
id(1)
id(bad)
select(c, 1, 2)
ok_or(None, 1)
x + b
copy(bx)
ha
END
cat "$parts/values" - > "$parts/arguments" << 'END'
-1
1 + 1
(1)
Some(None)
Some(s)
Ok(x)
Ok()
Err(b)
[x, 1]
[None, None, None]
[[1, 2, 3], [1, 2, 3]]
filled(1)
filled(x)
Box{v: bad}
Pair{a: 1, b: 2}
Pair{a: x, b: b}
Ghost{n: 1}
Plain{v: 1}
Tree.Node(x)
Tree.Two(Pair{a: 1, b: 2})
Color.Red
Color.Blue(1)
c
d
po
bg
cl
re
tr
gh
pl
co
id(x)
id(None)
x + 1
select(c, x, 1)
select(c, None, op)
ok_or(op, 1)
Dist(1)
bx.v
main
Box
T
arr[0]
sl[0]
wrapping_add(1, 2)
checked_add(x, 1)
i32(1)
not c
mut mx
mut my
mut mbx
mut marr
mut msl
mut mls
mut mpo
mut mbg
mut mcl
mut mop
mut mtr
mut x
mut zork
mut bad
mut mbx.v
mut marr[0]
mut msl[0]
mut mbg.items
mut mcl.items
mut mcl.part
mx
mbx
mls
msl
mut sl
END
sig='x: i32, b: u8, y: f32, c: bool, s: ref str, d: Dist, bx: ref Box[i32], arr: ref [3]i32, sl: ref []i32, ls: ref List[i32], po: ref Pool[i32], bg: ref Bag[i32], cl: ref Col[i32], op: Option[i32], re: Result[i32, i32], tr: ref Tree[i32], ha: Handle[i32], gh: Ghost[u8], pl: Plain, co: Color'
changed='mx: mut i32, my: mut f32, mbx: mut Box[i32], marr: mut [3]i32, msl: mut []i32, mls: mut List[i32], mpo: mut Pool[i32], mbg: mut Bag[i32], mcl: mut Col[i32], mop: mut Option[i32], mtr: mut Tree[i32]'

{
    cat "$parts/head"
    awk '{ print "fn p" NR "[T](p: " $0 ") {}" }' "$parts/forms"
} > "$parts/calls"
pairs "$parts/forms" "$parts/arguments" "fn f#($sig, $changed) {\\n    p@N(@B)\\n}" |
    sh "$here/functions.sh" "$folder" generic_calls 19 "$parts/calls"

cat > "$parts/both" << 'END'
T, q: T
Option[T], q: T
T, q: Option[T]
ref []T, q: T
T, q: ref []T
[3]T, q: T
Box[T], q: Box[T]
Result[T, i32], q: T
END
{
    cat "$parts/head"
    awk '{ print "fn p" NR "[T](p: " $0 ") {}" }' "$parts/both"
} > "$parts/twice"
pairs "$parts/values" "$parts/values" '@A, @B' > "$parts/lists"
pairs "$parts/both" "$parts/lists" "fn f#($sig) {\\n    p@N(@B)\\n}" |
    sh "$here/functions.sh" "$folder" generic_pairs 19 "$parts/twice"

cat > "$parts/wanted" << 'END'
let r = @B
let r: i32 = @B
let r: u8 = @B
let r: f32 = @B
let r: bool = @B
let r: str = @B
let r: Option[i32] = @B
let r: Option[i64] = @B
let r: [3]i32 = @B
let r: Box[i32] = @B
let r: Box[i64] = @B
let r: Box[Option[i32]] = @B
let r: Tree[i32] = @B
let r: Tree[i64] = @B
let r: Result[i32, i32] = @B
let r: zork = @B
let r: Plain = @B
let r: Color = @B
let r: Handle[i32] = @B
let r: Pair[i32, u8] = @B
let r: Box[zork] = @B
let r: [bad]i32 = @B
let r: Ghost[u8] = @B
let r: Ghost[zork] = @B
id(@B)
print(@B)
@C
drop @C
match (@B) {\n        Color.Red {}\n    }
END
{
    # Calls whose result has the type parameter in each of these forms.
    printf '%s\n' T 'Option[T]' 'Box[T]' '[3]T' 'Tree[T]' 'Result[T, i32]' > "$parts/gives"
    awk '{ print "r" NR "(1)\nr" NR "(x)\nr" NR "(300)\nr" NR "(None)\nr" NR "(bad)\nr" NR "(s)\nr" NR "(bx)" }' "$parts/gives"
    cat << 'END'
Box{v: 1}
Box{v: x}
Box{v: None}
Box{v: bad}
Box{v: zork}
Box{}
Box{w: 1}
Box{v: 1, w: 2}
Box{v: x, v: b}
Pair{a: 1, b: x}
Pair{b: 1, a: x}
Pair{a: None, b: 1}
Ghost{n: 1}
Ghost{n: bad}
Ghost{n: true}
Tree.Leaf
Tree.Node(1)
Tree.Node(x)
Tree.Node(None)
Tree.Node()
Tree.Node
Tree.Leaf(1)
Tree.Zork
Tree.Node(bad)
Tree.Two(Pair{a: 1, b: 2})
Tree.Two(Pair{a: x, b: x})
Tree.Two(1)
Box{v: Box{v: 1}}
Box{v: Tree.Leaf}
Box{v: [1, 2]}
Box{v: []}
Box{v: s}
Box{v: bx}
Box{v: copy(bx)}
Box{v: zeroed()}
Some(Box{v: 1})
Some(Tree.Leaf)
[Box{v: 1}]
[Box{v: 1}, Box{v: x}, Box{v: b}]
[Tree.Leaf, Tree.Node(1), Tree.Node(x)]
id(Box{v: 1})
id(Tree.Leaf)
END
} > "$parts/given"
{
    cat "$parts/head"
    awk '{ print "fn r" NR "[T](p: T) -> " $0 " {\n    for {}\n}" }' "$parts/gives"
} > "$parts/results"
pairs "$parts/wanted" "$parts/given" "fn f#($sig) {\\n    @A\\n}" |
    sh "$here/functions.sh" "$folder" generic_results 19 "$parts/results"

cat > "$parts/names" << 'END'
id
id[i32]
Box
Box[i32]
Box[i32].v
Box(1)
Box.v
Tree
Tree(1)
Tree[i32].Leaf
Tree{v: 1}
T
T(1)
T{v: 1}
T.v
T[0]
T.Leaf
id(T)
id(Box)
id(id)
id()
id(1, 2)
Some(T)
-T
T + 1
T == T
i32(T)
id == id
id(1).x
id(1)[0]
id(1) + b
id(x).v
id(bx)
Box{v: id(1)}.v
Box{v: id(x)}.v + b
Pair{a: 1, b: 2}.a
Tree.Node(1).x
Tree.Node(id)
END
cat > "$parts/spots" << 'END'
let r = @B
let r: i32 = @B
@C
@P = 1
mx = @B
if (@B) {}
return @B
print(@B)
match (@B) {\n        Tree.Leaf {}\n        Tree.Node(n) {}\n    }
for i in 0..(@B) {}
let T = @B
let id = @B
let r: T = @B
let r: [@B]i32 = zeroed()
let r: [1]T = [@B]
drop @C
mx += @B
defer @C
let r: Box[T] = @B
let r: T[i32] = @B
let r: Box[i32, i32] = @B
let r: Plain[i32] = @B
let r: Box = @B
let r: Box[Box] = @B
let r: id = @B
END
for generic in '' '[T]'; do
    extra=
    [ -z "$generic" ] || extra=', ta: T'
    pairs "$parts/spots" "$parts/names" "fn f#$generic(x: i32, b: u8, bx: ref Box[i32], mx: mut i32$extra) {\\n    @A\\n}"
done | sh "$here/functions.sh" "$folder" generic_places 19 "$parts/head"

cat > "$parts/inner" << 'END'
a
p.v
o
sl[0]
sl
arr
ls[0]
bx
copy(a)
copy(bx)
1
None
Some(copy(a))
[a]
[copy(a), copy(a), copy(a)]
Box{v: a}
Box{v: copy(a)}
Tree.Leaf
Tree.Node(copy(a))
zeroed()
filled(copy(a))
filled(1)
id(copy(a))
id(1)
id(a)
g#(copy(a), b)
g#(1, b)
select(c, copy(a), copy(a))
select(c, 1, 2)
ok_or(copy(o), copy(a))
a + a
a == a
-a
not a
a + 1
a < a
i32(a)
a.v
a[0]
a & a
1 << a
zork
bad
n
ha
Some(ha)
min(a, a)
checked_add(a, a)
bx.v
bx.w
x
Ok(copy(a))
same(copy(a), copy(a))
same(copy(a), 1)
same(1, copy(a))
two(copy(a), b)
two(b, b)
END
cat > "$parts/uses" << 'END'
let r = @B
let r: T = @B
let r: Option[T] = @B
let r: Box[T] = @B
let r: [3]T = @B
let r: i32 = @B
let r: U = @B
@C
print(@B)
return @B
ma = @B
msl[0] = @B
append(mut mls, @B)
drop @C
let r = insert(mut mp, @B)
if (@B) {}
for i in 0..(@B) {}
if (@B) is Some(z) {\n        let y: bool = z\n    }
let r: []T = alloc_filled(mut ar, 2, @B)
let r: Tree[T] = @B
mo = @B
END
generic='p: Box[T], o: Option[T], c: bool, n: i32, sl: ref []T, arr: ref [3]T, ls: ref List[T], bx: ref Box[T], ha: Handle[T], ma: mut T, msl: mut []T, mls: mut List[T], x: ref T, mp: mut Pool[T], mo: mut Option[T], ar: mut Arena'
{
    cat "$parts/head"
    # The functions that are called in the bodies: the number is that of the function in its program.
    awk 'BEGIN { for (i = 0; i < 19; i++) print "fn g" i "[T, U](a: T, b: U) -> T {\n    return copy(a)\n}" }'
} > "$parts/bodies"
pairs "$parts/uses" "$parts/inner" "fn f#[T, U](a: T, b: U, $generic) -> T {\\n    @A\\n    return copy(a)\\n}" |
    sh "$here/functions.sh" "$folder" generic_bodies 19 "$parts/bodies"

cat > "$parts/values_of" << 'END'
Tree[i32]
Tree[Box[u8]]
Flat[i32]
Flat[Tree[i32]]
Option[Box[i32]]
Option[Tree[i32]]
Result[Box[i32], Tree[i32]]
Box[i32]
Box[Tree[i32]]
Pair[Box[i32], Tree[u8]]
Ghost[i32]
Color
Box[Option[i32]]
Vec2
END
cat > "$parts/asks" << 'END'
let z: bool = n
let z: bool = n.v
let z: bool = n.a
print(n)
END
cat > "$parts/patterns" << 'END'
Tree.Node(n)
Tree.Two(n)
Tree.Deep(n)
Flat.One(n)
Some(n)
Ok(n)
Err(n)
Tree.Leaf(n)
Node(n)
Flat.Node(n)
Zork.A(n)
Flat.Zork(n)
Color.Blue(n)
Box.v(n)
END
cat > "$parts/reads" << 'END'
let z: bool = x
let z: bool = x.v
let z: bool = x.v.v
let z: bool = x.a
let z: bool = x.a.v
let z: bool = x.b
let z: bool = x.n
let z: bool = x.zork
let z: bool = x[0]
let z: bool = copy(x.v)
let z: bool = copy(x).v
let z: bool = Some(copy(x))
print(x.v)
x.v = 1
x.v.v = true
x.a = true
END
pairs "$parts/patterns" "$parts/asks" 'match x {\n        @A {\n            @B\n        }\n    }' > "$parts/arms"
pairs "$parts/patterns" "$parts/asks" 'if x is @A {\n        @B\n    }' >> "$parts/arms"
cat "$parts/reads" >> "$parts/arms"
{
    for mode in '' 'ref ' 'mut '; do
        pairs "$parts/values_of" "$parts/arms" "fn f#(x: $mode@A) {\\n    @B\\n}"
        sed -n 's/i32/T/p' "$parts/values_of" > "$parts/open"
        pairs "$parts/open" "$parts/arms" "fn f#[T](x: $mode@A) {\\n    @B\\n}"
    done
} | sh "$here/functions.sh" "$folder" generic_patterns 19 "$parts/head"

cat > "$parts/words" << 'END'
T
t
i32
Option
Vec2
Plain
Box
Zed
List
Some
None
min
zork
Handle
Color
Red
str
Arena
T_x
id
Ok
T, T
T, U
U, T
T, t
T, i32
U, U, T
Plain, T
T, Plain
END
cat > "$parts/kinds" << 'END'
fn f#[@B](p: T) {}
fn f#[@B]() {}
fn f#[@B](p: i32) {\n    let r = zork\n}
fn f#[@B](p: ref T) -> T {\n    return copy(p)\n}
fn f#[@B](p: ref T) {\n    let T = 1\n}
fn f#[@B](T: i32) {}
fn f#[@B](p: Ghost[T]) {\n    let r: Option[T] = None\n}
struct S#[@B] {\n    q: T\n}
struct S#[@B] {\n    q: i32\n}
union U#[@B] {\n    One(T)\n    Zero\n}
union U#[@B] {\n    One\n}
pub fn f#[@B](p: T) {}
END
pairs "$parts/kinds" "$parts/words" '@A' | sh "$here/functions.sh" "$folder" generic_heads 19 "$parts/head"

cat > "$parts/written" << 'END'
T
zork
bad
Box
Box[T]
Box[i32]
Box[Box[T]]
Box[zork]
Box[bad]
Box[T, T]
Box[str]
Box[List[T]]
Box[[]T]
Box[Arena]
Box[Bag[T]]
Box[Plain]
Plain[T]
i32[T]
T[T]
Pair[T]
Pair[T, zork]
Pair[str, i32]
Option[T]
Option[str]
Option[Option[T]]
Option[Box]
Handle[T]
Handle[str]
Handle[Box]
List[T]
Pool[T]
Pool[Box[T]]
Bag[T]
Ghost[T]
Ghost[str]
[]T
[3]T
[zork]T
[bad]T
[3]str
[3]Box
[3][]T
[1 + 1]Box[T]
[9000000]T
[9000000000]T
Box[[9000000]T]
Box[[90000000]i32]
Ghost[[90000000]i32]
Result[T, str]
Result[T]
Dist[T]
Color[T]
id
id[T]
Tree[T]
Tree
Vec2[T]
Box[Vec2]
Vec2
str[T]
Ghost[[9000000000]T]
Ghost[[9000000000]i32]
END
cat > "$parts/sites" << 'END'
fn f#[T](p: @B, o: T) {}
fn f#[T](p: ref @B, o: T) {}
fn f#[T](p: mut @B, o: T) {}
fn f#[T](o: T) -> @B {\n    for {}\n}
struct S#[T] {\n    q: @B\n}
union S#[T] {\n    One(@B)\n    Two\n}
fn f#[T](o: T) {\n    let r: @B = zeroed()\n}
fn f#[T](o: T, p: ref @B) {\n    let r: bool = p\n}
fn f#(T: i32) {\n    let r: @B = zeroed()\n}
type D# = distinct @B
let g#: @B = zeroed()
fn f#(p: ref @B) {}
struct S# {\n    q: @B\n}
END
pairs "$parts/sites" "$parts/written" '@A' | sh "$here/functions.sh" "$folder" generic_types 19 "$parts/head"

# A length that is not known can be any (13.3): such a type is no other than one of the same form, and as an argument it settles
# nothing.
cat > "$parts/before" << 'END'
struct Box[T] {
    v: T
}
union Tree[T] {
    Node(T)
}
struct Two[S, T] {
    a: S
    b: T
}
struct Fixed[T] {
    a: [n]T
    b: T
}
let n = n
fn one[T](a: ref T) -> T {
    return copy(a)
}
fn both[T](a: ref T, b: ref T) -> T {
    return copy(a)
}
fn in_box[T](a: ref Box[T], b: ref T) -> T {
    return copy(b)
}
fn second[S, T](a: ref Two[S, T]) -> T {
    return copy(a.b)
}
fn same[T](a: ref Two[T, T]) -> T {
    return copy(a.b)
}
fn fixed[T](a: ref [n]T) -> T {
    return copy(a[0])
}
END
awk 'BEGIN {
    forms = split("%|Option[%]|Box[%]|Tree[%]|Box[Box[%]]|Handle[%]|[3]%|Two[%, i32]|Two[%, %]|Fixed[u8]", form, "|")
    others = split("[n]u8|[2]u8|[2]i8|[n]i8", other, "|")
    texts = split("let x = both(a, b)|let x = both(b, a)|let x: bool = both(a, b)|let x: $ = one(a)|let x: $ = copy(a)|let x = [copy(a), copy(b)]|let x = in_box(Box{v: copy(a)}, b)|let x = in_box(Box{v: copy(b)}, a)|let x: bool = in_box(Box{v: copy(a)}, a)|let x: Box[$] = Box{v: copy(a)}|let x: bool = Box{v: copy(a)}|let x: bool = Tree.Node(copy(a))|let x: bool = one(a)|let x: bool = Some(copy(a))|let x: bool = copy(a)|let x: bool = second(a)|let x: bool = same(a)|let x: bool = fixed(a)|let x = Fixed{a: copy(a), b: true}|let x: bool = Fixed{a: copy(a), b: 1}", text, "|")
    for (f = 1; f <= forms; f++) for (o = 1; o <= others + 1; o++) for (t = 1; t <= texts; t++) {
        a = form[f]; gsub(/%/, "[n]u8", a)
        b = form[f]; gsub(/%/, other[o], b)
        if (o > others) b = "bool"
        line = text[t]; gsub(/[$]/, b, line)
        print "fn f#(a: ref " a ", b: ref " b ") {\\n    " line "\\n}"
    }
}' < /dev/null | "$here/functions.sh" "$folder" generic_unsure 17 "$parts/before"

# Errors of phase 7, two in each program: in one function, and in two ones in both orders, with the generic declarations before
# and after them. Each name of a part also is that of what calls it.
grep -v zork "$parts/head" > "$parts/clean"
awk -v folder="$folder" -v head="$parts/clean" '
    BEGIN {
        while ((getline line < head) > 0) before = before line "\n"
        growing = "fn deep[T](v: T) {\n    deep(Some(copy(v)))\n}\n"
        large = "fn hide[T](v: ref T) {\n    let p = pair(v)\n}\nfn pair[T](v: ref T) -> [2]T {\n    return [copy(v), copy(v)]\n}\n"
        wide = "fn wide[T](v: ref T) {\n    let p = copy(v)\n    look(p)\n}\nfn look[T](v: ref T) {}\n"
        lost = "fn lose[T](v: T) {\n    let p = copy(v)\n}\n"
        long = "struct Twice[A, B] {\n    n: u8\n}\n"
        for (i = 1; i < 10; i++)
            long = long "fn f" i "[T](v: ref T) {\n    let next: Twice[T, T] = Twice{n: 0}\n    f" i + 1 "(next)\n}\n"
        long = long "fn f10[T](v: ref T) {}\n"
        part[1] = ""; text[1] = ""
        part[2] = large; text[2] = "    let a: [9000000]u8 = zeroed()\n    hide(a)\n"
        part[3] = large; text[3] = "    let b: [9000000]u8 = zeroed()\n    let c = pair(b)\n"
        part[4] = large; text[4] = "    hide(1)\n"
        part[5] = wide; text[5] = "    let d: [6000000]u8 = zeroed()\n    wide(d)\n"
        part[6] = wide; text[6] = "    wide(2)\n"
        part[7] = long; text[7] = "    let e: u8 = 1\n    f1(e)\n"
        part[8] = long; text[8] = "    let g: u8 = 1\n    f4(g)\n"
        part[9] = growing; text[9] = "    deep(1)\n"
        part[10] = lost; text[10] = "    let h: Result[i32] = Ok()\n    lose(h)\n"
        part[11] = lost; text[11] = "    lose(3)\n"
        part[12] = ""; text[12] = "    let w: i32 = true\n"
        for (i = 1; i <= 12; i++)
            for (k = 1; k <= 12; k++) {
                parts = part[i] (part[k] == part[i] ? "" : part[k])
                write(before parts "fn main() {\n" text[i] "}\nfn other() {\n" text[k] "}\n")
                write(before "fn other() {\n" text[i] "}\nfn main() {\n" text[k] "}\n" parts)
                if (i < k) write(before parts "fn main() {\n" text[i] text[k] "}\n")
                write(before parts "fn inner[T](v: T) {\n" text[i] "}\nfn main() {\n    inner(true)\n" text[k] "}\n")
            }
    }
    function write(program,    file) {
        file = folder "/phase_" count++ ".chi"
        printf "%s", program > file
        close(file)
    }'
