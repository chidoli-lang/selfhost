#!/bin/sh
# Compares out/format with the official formatter on inputs that are not canonical
# or are at a limit: test files with a random layout, one program with a comment or
# a blank line at each place where a line may end, the limits of 12.6 and 16.3, and
# very long and very deep files. Run it in the sandbox, after build.sh:
#   test/format_edge.sh [number of random files] [seed]
# The limits of the parser, wrong programs and more deep files are in parse_edge.sh:
#   COMPARE=test/format.sh test/parse_edge.sh [number] [seed]
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
edge=$(mktemp -d) || exit 1
trap 'rm -rf "${edge:?}"' EXIT
number=${1:-3000}
seed=${2:-1}

# repeat <text> <times>: `\n` in the text is an LF.
repeat() {
    awk -v text="$1" -v times="$2" 'BEGIN { for (i = 0; i < times; i++) printf "%s", text }'
}
# body <name>: a file with standard input as the statements of a function.
body() {
    { echo 'fn main() {'; cat; echo '}'; } > "$edge/$1.chi"
}
# padded <name> <bytes>: standard input and a comment, so many bytes together.
padded() {
    cat > "$edge/part"
    size=$(($(wc -c < "$edge/part")))
    { cat "$edge/part"; printf '// '; repeat x $(($2 - size - 4)); echo; } > "$edge/$1.chi"
    rm "$edge/part"
}

# 16.3: the output has the most bytes, or one more. The input has the most or less.
most=4194304
echo 'fn main() {}' | padded size_most $most
echo 'fn main() {}' | padded size_over $((most + 1))
for n in 1000 1001; do
    { echo 'fn main() {}'; repeat '//x\n' $n; } | padded grows_comments_$n $((most - 1000))
    { repeat '//x\n' $n; echo 'fn main() {}'; echo; echo; } | padded grows_before_$n $((most - 1000 + 1))
    # Each `a=b` gets two spaces, and the body its indentation: 6 bytes for a line.
    { echo 'fn main() {'; repeat 'a=b\n' $n; echo '}'; } | padded grows_spaces_$n $((most - 6000))
done
# Without the final line end.
printf 'fn main() {}\n// %s' "$(repeat x $((most - 16)))" > "$edge/grows_end.chi"
printf 'fn main() {}\n// %s' "$(repeat x $((most - 17)))" > "$edge/grows_end_most.chi"
printf 'fn main() {} // %s\n' "$(repeat x $((most - 17)))" > "$edge/grows_space.chi"
printf 'fn main() {} // %s\n' "$(repeat x $((most - 18)))" > "$edge/grows_space_most.chi"
# The example of 16.3. An error of the source goes first.
{ repeat '//x\n' 1048570; echo 'fn main() {}'; } > "$edge/example.chi"
{ echo '//x'; echo 'fn main() {}'; } > "$edge/example_one.chi"
{ repeat '//x\n' 1048570; echo 'fn main() }'; } > "$edge/example_wrong.chi"
# Far over the limit: long lines inside of 255 blocks.
{ repeat 'if a {\n' 255; repeat 'f()\n' 200000; repeat '}\n' 255; } | body grows_blocks
{ echo 'f('; repeat '1,' 499990; echo; echo ')'; } | body grows_list
# Shrinks from the limit.
{ echo 'fn main() {}'; repeat '\n' $((most - 13)); } > "$edge/shrinks_blank.chi"
{ echo 'fn main() {}'; repeat '    \r\n' 699000; } > "$edge/shrinks_spaces.chi"
{ printf 'fn main() {} //'; repeat ' ' $((most - 16)); echo; } > "$edge/shrinks_comment.chi"

# The limits that the lexer checks (12.6).
{ printf 'let a = 1'; repeat ' + 1' 499998; echo; } > "$edge/tokens_most.chi"
{ printf 'let a = 1'; repeat ' + 1' 499998; echo; echo let; } > "$edge/tokens_over.chi"
for n in 255 256; do
    { printf 'let '; repeat a $n; echo '=1'; } > "$edge/name_$n.chi"
done
for n in 256 257; do
    { printf 'let a='; repeat '( ' $n; printf 1; repeat ' )' $n; echo; } > "$edge/open_$n.chi"
done

# Long files.
{ printf 'let a =\n1'; repeat '+\n1' 499990; echo; } > "$edge/long_continued.chi"
{ echo 'f('; repeat '1,' 300000; echo; echo ')'; } | body long_list
{ printf 'f('; repeat '1 ,' 499980; echo ')'; } | body long_list_line
{ repeat 'a=1\n' 333320; } | body long_statements
{ repeat 'a=1\n\n\n' 300000; } | body long_blank
{ repeat 'fn f(){}\n' 160000; } > "$edge/long_functions.chi"
{ repeat 'fn f(){} //\n//\n\n//\n\n' 120000; } > "$edge/long_functions_comments.chi"
{ repeat 'let a=1\n' 200000; echo 'type A=distinct i32'; repeat 'let a=1\n' 40000; } > "$edge/long_constants.chi"
{ repeat 'import  a\n' 300000; } > "$edge/long_imports.chi"
{ repeat '//\n' 1398101; } > "$edge/long_comments.chi"
{ repeat '//\n\n' 1048576; } > "$edge/long_comments_blank.chi"
{ echo 'fn f() {}'; repeat '//\n' 1398000; echo 'fn g() {}'; } > "$edge/long_between.chi"
{ echo 'let a = ('; repeat '//\n' 500000; echo '1)'; } > "$edge/long_inside.chi"
{ printf 'if a {\n}'; repeat 'else if a {\n\n}' 199990; echo; } | body long_else
{ echo 'match a {'; repeat 'A{ }\n' 65536; echo '}'; } | body long_match
: > "$edge/no_bytes.chi"
printf ' \t\r\n\n' > "$edge/no_token.chi"
printf '\n //' > "$edge/no_token_comment.chi"

# Deep files: 256 brackets, the most, in each other.
{ repeat 'if a {\n' 255; echo '//x'; repeat '}\n' 255; } | body deep_blocks
{ repeat 'match a {\nA {\n' 127; repeat '}\n' 254; } | body deep_match
for n in 1 2 254 255; do
    { repeat 'f(\n' $n; printf 1; repeat ',\n)' $n; echo; } | body deep_calls_$n
    { repeat 'f(\n' $n; echo 1; repeat ',\n)' $n; echo; } | body deep_wrong_$n
    { printf 'f('; repeat 'a, 1 +\nf(' $((n - 1)); printf 1; repeat ',\n//x\n)' $n; echo; } | body deep_continued_$n
    { printf 'let a = '; repeat '[[1], 1 *\n-[' $((n / 2)); printf 1; repeat ',\n], 2, //x\n]' $((n / 2)); echo; } | body deep_arrays_$n
    { printf 'let a = '; repeat '(\n' $n; printf 1; repeat ')' $n; echo; } | body deep_parens_$n
    { printf 'let a = '; repeat 'A{a:\n' $n; printf 1; repeat ',\n}' $n; echo; } | body deep_literals_$n
    { printf 'let a: '; repeat 'List[\n' $n; printf a; repeat ']' $n; echo; } | body deep_types_$n
done

# One program with all forms, with the lists on one line and on several. At each
# place where a line may end, in turn: a comment, one on a line of its own, blank
# lines, and both. In a list on one line this is mostly an error.
cat > "$edge/whole.txt" <<'END'
import b
import c
export "s"
@noalloc
pub fn f[T](a: ref b.T, c: mut soa [4][]List[T]) -> Map[u8, i32] {
    var x: i32 = move y
    if not a.b[1]? == - -2 {} else if b {
        a += b.c(mut a, S.C(1), S{a: 1, b: [1, 2]}, E{})
    } else {
        defer f(1)
    }
    if a + b {} else if c and f(1) {} else if d or g(1) {
        a[0][1] = (f(1)?)[0] & ~1 | 1 .a
        a = -~b - ~-c + -(d) * 1.5 .a / 0x1F .b
    } else {}
    for i in f()? ..not n {}
    for i in 0..n + 1 {
        continue
    }
    for a {}
    for {
        break
    }
    arena m(4) {
        g()
    }
    match move x {
        Some(v) {}
        b.S.C {
            return
        }
    }
    match b {}
    return [1][0]
}
struct S[A, B] {
    a: i32
    b: Pair[A, []b.B]
}
union U {
    A(i32)
    B
}
let a = 1
let c = "a  b" == 'c'
pub let d: f32 = 1.5
type M = distinct f32
resource R
extern "b" fn h() -> i32
@noalloc
extern "c" fn i(a: i32)
export "d" fn j(a: move R) -> bool {
    return true
}
END
mv "$edge/whole.txt" "$edge/whole.chi"
echo "$edge/whole.chi" > "$edge/sources"
awk -v plain=1 -v prefix="$edge/wide" -v sources="$edge/sources" -f test/relayout.awk
for name in whole wide; do
awk -v name="$edge/$name.chi" -v folder="$edge/place_$name" '
BEGIN {
    while ((getline line < name) > 0) text = text line "\n"
    # Break the line where the source has one, and after what no terminator follows.
    split("//x\n@\n//x\n@\n\n\n@ //x\n\n//y\n\n\n//z\n\n", put, /@/)
    for (i = 1; i <= length(text); i++) {
        a = substr(text, 1, i)
        if (a !~ /(\n|[(\[,:=+*|&.~<>-]| (and|or|not|if|for|in|let|var|fn|mut|ref|move|match|distinct|struct|union|type|pub|arena|defer|soa)|^pub) ?$/) continue
        for (k = 1; k <= 4; k++) {
            p = put[k]
            if (a ~ /\n$/) sub(/^\n/, "", p)
            out = folder "_" i "_" k ".chi"
            printf "%s%s%s", a, p, substr(text, i + 1) > out
            close(out)
        }
    }
}'
done

# Random layouts, by eight at once.
if [ "$number" -gt 0 ]; then
    { echo "$edge/whole.chi"; find .tools/tests -name '*.chi' -size -20 | sort; ls src/output.chi src/format_main.chi src/parse_main.chi; } > "$edge/sources"
    for part in 1 2 3 4 5 6 7 8; do
        awk -v files=$(((number + 7) / 8)) -v seed=$((seed * 8 + part)) -v prefix="$edge/random_${part}_" \
            -v sources="$edge/sources" -f test/relayout.awk &
    done
    wait
fi

find "$edge" -name '*.chi' | sort > "$edge/files"
test/format.sh -l "$edge/files"
status=$?
if [ $status -ne 0 ]; then
    # The inputs are gone after this, so keep them for a look.
    rm -rf out/edge
    mkdir -p out/edge
    find "$edge" -name '*.chi' -exec cp {} out/edge/ \;
fi
exit $status
