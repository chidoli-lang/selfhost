#!/bin/sh
# Makes programs with vectors for test/compile_edge.sh in the folder that is given, as test/grids.sh does (section 22).
# Each function has one statement and one error at most (13.3).
#
#   grid_vector_pairs_*      each two operands with each operator
#   grid_vector_products_*   the same for `*` and `/` where a type is expected
#   grid_vector_places_*     an expression with vectors, `dot`, `cross`, `sqrt` or a swizzle, in each place for a value
#   grid_vector_constants_*  the same as the value of a global constant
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
let bad: i64 = zork
struct My {
    x: f32
    y: f32
}
struct Hold {
    v: Vec2
    w: Vec3
}
type Len = distinct f32
let g: Vec2 = zeroed()
let k: f32 = 2.0
fn give() -> Vec2 {
    return Vec2{x: 1.0, y: 2.0}
}
fn take(v: Vec2) {}
fn look(v: ref Vec2) {}
fn turn(v: mut Vec2) {}
fn push(v: mut f32, w: Vec2) {}
END
sig='a: Vec2, b: Vec2, c: Vec3, d: Vec4, s: f32, n: f64, i: i32, o: bool, l: Len, m: My, h: ref Hold, arr: ref [2]Vec2, op: Option[Vec2], t: ref str, mv: mut Vec2, mh: mut Hold, ms: mut f32, mi: mut i32, mc: mut Vec3'
cat > "$parts/few" << 'END'
a
c
-a
(a)
s
n
i
1
1.0
bad
zork
zeroed()
sqrt(s)
sqrt(a)
-b
a * s
s * a
1.0 * a
None
give()
a.x
select(o, a, b)
dot(a, b)
g
END
cat "$parts/few" - > "$parts/operands" << 'END'
b
o
l
m
k
-2.0
1.0e50
(2.0)
t
sqrt(2.0)
a + b
s * 2.0
Vec2{x: 1.0, y: 2.0}
c.xy
c.yz
h.v
arr[0]
select(o, s, 1.0)
f32(n)
a.xz
a + c
Some(a)
copy(a)
cross(c, c)
END
cat > "$parts/signs" << 'END'
*
/
+
-
==
<
%
<<
and
&
END

pairs "$parts/operands" "$parts/signs" '@A @B' > "$parts/lefts"
pairs "$parts/lefts" "$parts/operands" "fn f#($sig) {\\n    let r = @A @B\\n}" |
    sh "$here/functions.sh" "$folder" vector_pairs 19 "$parts/head"

printf '%s\n' f32 Vec2 Vec3 i32 zork > "$parts/wanted"
printf '%s\n' '*' / > "$parts/signs"
pairs "$parts/few" "$parts/signs" '@A @B' > "$parts/lefts"
pairs "$parts/lefts" "$parts/few" '@A @B' > "$parts/products"
pairs "$parts/wanted" "$parts/products" "fn f#($sig) {\\n    let r: @A = @B\\n}" |
    sh "$here/functions.sh" "$folder" vector_products 19 "$parts/head"

cat "$parts/operands" - > "$parts/values" << 'END'
a * s * s
s * s * a
s * (s * a)
a * (s * s)
a * (b * s)
(a * s) * b
a / s / s
1.0 / a
1.0 / -a
s / a
true / a
a * -b
a * (b + b)
a * sqrt(b)
a * (2)
-(a * s)
not a
~a
sqrt(4)
sqrt(4.0)
sqrt(l)
sqrt(i)
sqrt(o)
sqrt(t)
sqrt(bad)
sqrt(zork)
sqrt(-1.0)
sqrt()
sqrt(s, s)
sqrt(a.x, a.y)
sqrt(None)
sqrt(zeroed())
sqrt(sqrt(2.0))
sqrt(1.0 + 2.0)
sqrt(s + 1)
dot(a, c)
dot(1.0, 2.0)
dot(s, 1.0)
dot(1.0, s)
dot(a, zork)
dot(zork, a)
dot(bad, a)
dot(a)
dot(a, b, c)
dot(c, c)
dot(d, d)
dot(a, 1.0)
dot(1.0, a)
dot(zeroed(), a)
dot(a, zeroed())
dot(i, i)
dot(i, a)
dot(m, m)
dot(a * 2.0, -b)
dot(None, a)
dot(op, op)
cross(a, b)
cross(c, a)
cross(c, 1.0)
cross(c, zeroed())
cross(zork, c)
cross(c, zork)
cross(c)
cross(bad, c)
cross(c, d)
cross(-c, c * 2.0)
a.xy
a.yx
a.xxxx
a.xxxxx
a.xyw
d.wzyx
d.w
a.z
a.len
a.rgb
m.xy
m.x
c.zzz.y
c.xy.z
c.xy.yx
c.xy.yx.x
(c.xy).x
(a + b).x
(a + b).yx
(a * s).xx
give().x
give().yx
zork.xy
bad.xy
h.v.xy
h.w.zyx.xy
arr[0].xy
arr[1].yx.y
op.xy
t.xy
Vec2{x: 1.0}
Vec2{y: 1.0, x: 1.0}
Vec2{x: 1, y: 1.0}
Vec2{x: i, y: 1.0}
Vec2{x: zork, y: 1.0}
Vec2{}
Vec2{x: 1.0, y: 1.0, z: 1.0}
Vec3{x: 1.0, y: 2.0, z: 3.0}
Vec4{x: 1.0, y: 2.0, z: 3.0, w: s}
Vec2(1.0, 2.0)
Vec2
Vec2(a)
Vec2()
Vec5{x: 1.0}
Vec2.x
dot
cross
sqrt
Vec2{x: 1.0, y: 2.0}.yx
[a, b]
[a, c]
[a * 2.0, zeroed()]
Hold{v: a * 2.0, w: c}
Hold{v: 2.0 * 2.0, w: c}
Hold{v: 2.0 * a, w: c.xy}
Some(a * 2.0)
Some(2.0 * a)
ok_or(op, 1)
min(a, b)
select(o, a * 2.0, zeroed())
select(o, 2.0 * s, a)
select(o, a.xy, zeroed())
wrapping_add(a, b)
checked_add(a, b)
op?
i32(a)
f32(a)
Len(a)
a[0]
a.x + 1
a.x * a
a.x * i
END
cat > "$parts/spots" << 'END'
let r = @B
let r: f32 = @B
let r: f64 = @B
let r: i32 = @B
let r: Vec2 = @B
let r: Vec3 = @B
let r: [2]Vec2 = @B
let r: Option[Vec2] = @B
let r: zork = @B
let r: My = @B
take(@B)
look(@B)
turn(mut @P)
turn(@B)
take(mut @P)
push(mut mv.x, @B)
push(mut ms, @B)
push(mut @P, a)
print(@B)
@C
drop @C
mv = @B
mv += @B
mv -= @B
mv *= @B
mv /= @B
ms *= @B
mi *= @B
mc *= @B
mh.v *= @B
mh.v.x *= @B
mv.xy = @B
mv.xy.x = @B
mv.x = @B
mv %= @B
mv <<= @B
@P = a
@P *= 2.0
@P += a
if (@B) {}
assert(@B)
for z in 0..(@B) {}
if (@B) is Some(z) {}
let r = -(@B)
let r = [@B]
let r = Some(@B)
let r = @B == a
zork *= @B
bad *= @B
a *= @B
END
pairs "$parts/spots" "$parts/values" "fn f#($sig) {\\n    @A\\n}" |
    sh "$here/functions.sh" "$folder" vector_places 19 "$parts/head"

cat > "$parts/constants" << 'END'
let bad: i64 = zork
struct Hold {
    v: Vec2
    w: Vec3
}
let g: Vec2 = Vec2{x: 1.0, y: 2.0}
let h: Vec3 = Vec3{x: 1.0, y: 2.0, z: 3.0}
let k: f32 = 2.0
let n: f64 = 2.0
let i: i32 = 2
END
cat > "$parts/given" << 'END'
Vec2{x: 1.0, y: 2.0}
zeroed()
g
copy(g)
-g
g * k
k * g
g / k
k / g
g * g
g + g
g + h
g - zeroed()
g * 2.0
2.0 * g
g * 2
g * (1.0 / 0.0)
g / 0.0
-(-g) * 3.0 + g
g.x
g.yx
dot(g, g)
sqrt(2.0)
cross(h, h)
h * 2.0
(g)
Vec2{x: k, y: -k}
Vec2{x: k * 3.0, y: 1.0} * k
Some(g * 2.0)
[g, g * 2.0]
[g * 2.0, -g]
filled(g * 2.0)
Hold{v: g * 2.0, w: h}
Hold{v: g, w: -h}
bad * g
g * bad
g * zork
zork * g
f32(1)
g * f32(3)
g * n
select(true, g, g)
Vec2{x: 0.1, y: 0.2} * 3.0
Vec2{x: 1.0, y: i}
g == g
copy(g) * 2.0
(g + g) / (k + k)
copy(g * 2.0)
END
printf '%s\n' '' ': Vec2' ': Vec3' ': f32' ': [2]Vec2' ': Option[Vec2]' ': Hold' ': zork' > "$parts/wanted"
pairs "$parts/wanted" "$parts/given" 'let r#@A = @B' |
    sh "$here/functions.sh" "$folder" vector_constants 19 "$parts/constants"
