#!/bin/sh
# How `print` writes (12.4, 14.8): each line in one write, and after a short write or EINTR the rest, with
# nothing lost and nothing twice. Run it in the sandbox, after build.sh.
set -eu
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
temp=$(mktemp -d "${TMPDIR:-/tmp}/writes.XXXXXX")
trap 'rm -rf "$temp"' EXIT
cat > "$temp/lines.chi" << 'END'
fn main() {
    arena a(100000) {
        for n in 0..12 {
            let some: []u8 = alloc_filled(mut a, n, 97)
            print(copy_string(mut a, some))
        }
        for n in 509..516 {
            let some: []u8 = alloc_filled(mut a, n, 98)
            print(copy_string(mut a, some))
        }
        let many: []u8 = alloc_filled(mut a, 5000, 99)
        print(copy_string(mut a, many))
    }
    print("")
    print(true)
    print(false)
    print(-9223372036854775808)
    let u: u64 = 18446744073709551615
    print(u)
    let f: f32 = 0.1
    print(f)
    print(-1.7976931348623157e308)
}
END
out/compile "$temp/lines.chi" > "$temp/lines.c"
"${CHIDOLI:-.tools/chidoli}" build "$temp/lines.chi" -o "$temp/official"
"$temp/official" > "$temp/want"
awk '{ print length($0) + 1 }' "$temp/want" > "$temp/sizes"
for part in all 1 7 600; do
    set -- -include test/short_writes.h
    [ $part = all ] || set -- "$@" "-DCHD_PART=$part"
    # shellcheck disable=SC2046
    ${CC:-clang} $(test/c_flags.sh "${CC:-clang}") "$@" "$temp/lines.c" -o "$temp/lines" -lm
    "$temp/lines" > "$temp/got" 2> "$temp/writes"
    cmp "$temp/want" "$temp/got"
    [ $part != all ] || cmp "$temp/sizes" "$temp/writes"
    echo "writes of at most $part bytes: $(wc -l < "$temp/writes") for $(wc -l < "$temp/want") lines, the same output"
done
