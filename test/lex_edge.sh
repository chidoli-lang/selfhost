#!/bin/sh
# Compares out/lex with the official compiler on inputs that the test files do
# not have: the limits of 12.6 from both sides, and random lines made of the
# pieces that sections 2, 12.6 and 31 speak of. Run it in the sandbox, after
# build.sh: test/lex_edge.sh [number of random files] [seed]
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
edge=$(mktemp -d)
trap 'rm -rf "$edge"' EXIT

# repeat <text> <times>: `\n` in the text is an LF.
repeat() {
    awk -v text="$1" -v times="$2" 'BEGIN { for (i = 0; i < times; i++) printf "%s", text }'
}

# The size: 4,194,304 bytes, and one more. As comments, so that the layout
# stays as it is. In the second pair, the byte over the limit ends a line.
{ echo 'fn main() {}'; printf '// '; repeat x 4194287; echo; } > "$edge/size_most.chi"
{ echo 'fn main() {}'; printf '// '; repeat x 4194288; echo; } > "$edge/size_over.chi"
{ echo 'let a = $'; repeat '// 456\n' 599185; echo '//'; } > "$edge/size_over_lines.chi"
# The number of tokens, without the terminators.
{ repeat 'a a a a a a a a a\n' 111111; echo 'a'; } > "$edge/tokens_most.chi"
{ repeat 'a a a a a a a a a\n' 111111; echo 'a b'; } > "$edge/tokens_over.chi"
{ echo '$ ;'; repeat ', , , , , , , , , ,\n' 100000; } > "$edge/tokens_over_after_error.chi"
{ repeat 'a\n' 1000000; } > "$edge/tokens_most_lines.chi"
# The most comments.
{ repeat '//\n' 1398101; } > "$edge/comments_most.chi"
# Names and brackets.
for n in 255 256; do
    { printf 'let '; repeat a $n; echo ' = 1'; } > "$edge/name_$n.chi"
    { printf 'let _'; repeat 9 $((n - 1)); echo ' = 1'; } > "$edge/underscore_$n.chi"
    { printf 'let a = $ '; repeat a $n; echo; } > "$edge/name_after_error_$n.chi"
    { printf 'let a = "'; repeat a $n; printf '" // '; repeat a $n; echo; } > "$edge/no_name_$n.chi"
    { printf '))'; repeat '(' $((n + 1)); echo; } > "$edge/open_$n.chi"
    { printf '"(((" "((( '; echo; printf '(]'; repeat '[{' 128; repeat '(' $((n - 255)); echo; } > "$edge/mixed_$n.chi"
done
# No token, no line end, only blanks.
: > "$edge/empty.chi"
printf ' \t\r\n\n' > "$edge/blank.chi"
printf 'fn main() {}' > "$edge/no_end.chi"
printf 'fn main() {}\r' > "$edge/cr_at_end.chi"
printf 'fn main() {} // a\r' > "$edge/cr_after_comment.chi"

awk -v files="${1:-3000}" -v seed="${2:-1}" -v folder="$edge" '
function add(piece) { pieces[count++] = piece }
BEGIN {
    srand(seed)
    split("fn let if return break true false nil while_ while self a b2 x_ _ _a E e e5 x 0 1 9 00 01 0x 0b 0X 0x1F 0b10 0b2 0x_1 1_ 1__2 1_000 1. .5 . .. ..= ... 1.0 1.0e 1.0e5 1.0E-3 e+ e- 1e5 0x1e 18446744073709551615 18446744073709551616 0xFFFFFFFFFFFFFFFF 0x10000000000000000 + - * / % & | ^ ~ << >> = == ! != < > <= >= += -= -> ++ -- && || := : :: ? ?. ?? @ @noalloc @noallocs $ # ` ; ( ) [ ] { } , /* */ // /// \\ \\\\ \\n \\t \\r \\\" \\\047 \\u{41} \\u{} \\u{D7FF} \\u{D800} \\u{E000} \\u{10FFFF} \\u{110000} \\u{0000041} \\u{4 \\u \\d", names, " ")
    for (i in names) add(names[i])
    for (i = 0; i < 12; i++) { add("\""); add("\047") }
    for (i = 0; i < 12; i++) add(" ")
    for (i = 0; i < 4; i++) { add("\n"); add("\r\n") }
    add("\t"); add("\r"); add("\001"); add("\037"); add("\177"); add("\"a\""); add("\047a\047"); add("\047\\n\047"); add("\"\\\"\"")
    # Characters of 2, 3 and 4 bytes, the byte order mark, and bytes that begin none.
    add("\303\251"); add("\342\202\254"); add("\360\237\230\200"); add("\357\273\277"); add("\357\277\277")
    add("\200"); add("\301\201"); add("\340\237\277"); add("\355\240\200"); add("\360\217\277\277"); add("\364\220\200\200")
    add("\365\200\200\200"); add("\303"); add("\342\202"); add("\360\237\230"); add("\377")
    for (n = 0; n < files; n++) {
        name = folder "/random_" n ".chi"
        size = 1 + int(rand() * 12)
        for (i = 0; i < size; i++) printf "%s", pieces[int(rand() * count)] > name
        close(name)
    }
}'

find "$edge" -name '*.chi' | sort | xargs test/lex.sh
status=$?
if [ $status -ne 0 ]; then
    # The inputs are gone after this, so keep them for a look.
    rm -rf out/edge
    cp -R "$edge" out/edge
fi
exit $status
