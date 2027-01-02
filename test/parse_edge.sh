#!/bin/sh
# Compares the errors of out/parse with the official compiler on inputs that the
# test files do not have: the limits of 12.6 from both sides, very deep trees,
# test files with random changes of their tokens and lines, and random pieces of
# code. Run it in the sandbox, after build.sh:
#   test/parse_edge.sh [number of random files of each sort] [seed]
# With 0 random files, only the first part. COMPARE is another script for the
# comparison: test/format.sh.
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
edge=$(mktemp -d) || exit 1
trap 'rm -rf "${edge:?}"' EXIT

# repeat <text> <times>: `\n` in the text is an LF, `#` the number of the time.
repeat() {
    awk -v text="$1" -v times="$2" 'BEGIN {
        # A gsub for each time takes mawk minutes. With "#" for /#/, some awks split at each LF too.
        parts = split(text, part, /#/)
        for (i = 0; i < times; i++) {
            printf "%s", part[1]
            for (k = 2; k <= parts; k++) printf "%s%s", i, part[k]
        }
    }'
}
# body <name>: a file with standard input as the statements of a function.
body() {
    { echo 'fn main() {'; cat; echo '}'; } > "$edge/$1.chi"
}

# Members, arms, parameters and elements: the most, and one more.
for n in 65536 65537; do
    { echo 'struct A {'; repeat '    a#: u8\n' $n; echo '}'; } > "$edge/fields_$n.chi"
    { echo 'union A {'; repeat '    A#\n' $n; echo '}'; } > "$edge/cases_$n.chi"
    { echo '    match a {'; repeat '        A# {}\n' $n; echo '    }'; } | body arms_$n
    { printf 'fn f('; repeat 'a#: u8, ' $n; echo ') {}'; } > "$edge/parameters_$n.chi"
    { printf 'let a = ['; repeat '#, ' $n; echo ']'; } > "$edge/elements_$n.chi"
    # Without a limit in the grammar.
    { printf '    f('; repeat '#, ' $n; echo ')'; } | body arguments_$n
    { printf 'let a = A{'; repeat 'a#: 1, ' $n; echo '}'; } > "$edge/inits_$n.chi"
done
# What follows the most is no member: another error, or none.
{ echo 'struct A {'; repeat '    a#: u8\n' 65536; echo '    + a'; } > "$edge/fields_end.chi"
{ printf 'let a = ['; repeat '#, ' 65536; echo 'if a]'; } > "$edge/elements_end.chi"
{ printf 'let a = ['; repeat '#, ' 65536; echo 'mut a]'; } > "$edge/elements_mut.chi"
{ printf 'let a = ['; repeat '#, ' 65536; echo '(1 +]'; } > "$edge/elements_paren.chi"
for n in 127 128; do
    { printf 'extern "a" fn f('; repeat 'a#: u8, ' $n; echo ')'; } > "$edge/extern_$n.chi"
    { printf 'export "a" fn f('; repeat 'a#: u8, ' $n; echo ') {}'; } > "$edge/export_$n.chi"
    { printf 'fn f('; repeat 'a#: u8, ' $n; echo ') {}'; } > "$edge/fn_$n.chi"
done
for n in 64 65; do
    { printf 'fn f[A'; repeat ', T#' $((n - 1)); echo ']() {}'; } > "$edge/type_parameters_$n.chi"
    { printf 'struct S[A'; repeat ', T#' $((n - 1)); echo '] {'; echo '}'; } > "$edge/type_parameters_struct_$n.chi"
    { printf 'fn f(a: S[A'; repeat ', T#' $((n - 1)); echo ']) {}'; } > "$edge/type_arguments_$n.chi"
done
# Unary operators.
for n in 256 257; do
    { printf 'let a = '; repeat 'not ' $n; echo b; } > "$edge/not_$n.chi"
    { printf 'let a = '; repeat '- ' $n; echo b; } > "$edge/minus_$n.chi"
    { printf 'let a = '; repeat 'not ' 128; repeat '~- ' $(((n - 128) / 2)); [ $n = 256 ] || printf '~'; echo b; } > "$edge/unary_$n.chi"
    { printf 'let a = '; repeat 'not ' $n; echo '+'; } > "$edge/not_wrong_$n.chi"
    { printf 'let a = '; repeat '- ' $n; echo ')'; } > "$edge/minus_wrong_$n.chi"
    { printf 'let a = '; repeat '- ' $n; echo ' not b'; } > "$edge/minus_not_$n.chi"
    { printf 'let a = - b + '; repeat '- ' $n; echo 'b'; } > "$edge/minus_right_$n.chi"
done

# Chains up to the limit of the tokens.
{ printf 'let a = 1'; repeat ' + 1' 499998; echo; } > "$edge/chain_plus.chi"
{ printf 'let a = b'; repeat ' and b' 499998; echo; } > "$edge/chain_and.chi"
{ printf 'let a = b'; repeat ' or not b' 333332; echo; } > "$edge/chain_not.chi"
{ printf 'let a = b'; repeat '.b' 499998; echo; } > "$edge/chain_field.chi"
{ printf 'let a = b'; repeat '[0]' 333332; echo; } > "$edge/chain_index.chi"
{ printf '    b'; repeat '.b' 499990; echo ' = 1'; } | body chain_target
{ printf '    f(mut b'; repeat '[0]' 333320; echo ')'; } | body chain_mut
{ printf 'let a: '; repeat '[]' 499995; echo 'b = 1'; } > "$edge/chain_slice.chi"
{ printf 'let a: '; repeat '[1]' 333330; echo 'b = 1'; } > "$edge/chain_array.chi"
{ printf 'let a: '; repeat 'soa []' 333330; echo 'b = 1'; } > "$edge/chain_soa.chi"
{ printf 'let a: '; repeat 'soa ' 1000; echo 'b = 1'; } > "$edge/chain_soa_wrong.chi"
{ printf '    if a {\n    }'; repeat ' else if a {\n    }' 199990; echo; } | body chain_if
{ printf '    if a {\n    }'; repeat ' else if a {\n    }' 199980; echo ' else {'; echo '    }'; } | body chain_else
{ printf '    if a {\n    }'; repeat ' else if a {\n    }' 199980; echo ' else {'; echo '    } else {}'; } | body chain_else_wrong
{ repeat '    a = 1\n' 333330; } | body statements
{ repeat 'import a#\n' 280000; } > "$edge/imports.chi"
{ repeat 'import a\n' 300000; echo 'fn f() {'; repeat '    a.b()\n' 60000; echo '}'; } > "$edge/imports_same.chi"

# After `defer`, a wrong call is looked at once more: the nodes must not be made
# twice.
{ printf 'fn f() {\n    defer g(a'; repeat '+a' 100; echo ').x'; echo '}'; } > "$edge/defer_member.chi"
{ printf 'fn f() {\n    defer g(a'; repeat '+a' 400000; echo ').x()'; echo '}'; } > "$edge/defer_method.chi"
{ printf 'fn f() {\n    defer (a'; repeat '+a' 400000; echo ').x'; echo '}'; } > "$edge/defer_paren.chi"

# Brackets inside each other: 256, the most, and wrong ends of them. With all ten
# precedences before each bracket, the calls of the parser are at their deepest.
levels='a or a and not a == a | a ^ a \& a << a + a * -'
for n in 1 2 255; do
    for wrong in '' '+'; do
        name=$n$([ -z "$wrong" ] || echo _wrong)
        { printf 'let a = ('; repeat '(' $n; echo "1$wrong$(repeat ')' $n))"; } > "$edge/paren_$name.chi"
        { printf 'let a = ['; repeat '[' $n; echo "1$wrong$(repeat ']' $n)]"; } > "$edge/array_$name.chi"
        { printf 'let a = f('; repeat "${levels}f(" $n; echo "1$wrong$(repeat ')' $n))"; } > "$edge/call_$name.chi"
        { printf 'let a = f('; repeat "a, ${levels}A.B(" $n; echo "1$wrong$(repeat ')' $n))"; } > "$edge/value_$name.chi"
        { printf 'let a = A{a: '; repeat "${levels}A{a: " $n; echo "1$wrong$(repeat '}' $n)}"; } > "$edge/init_$name.chi"
        { printf 'let a = a['; repeat "${levels}a[" $n; echo "1$wrong$(repeat ']' $n)]"; } > "$edge/index_$name.chi"
        { printf 'let a = ['; repeat "${levels}[" $n; echo "1$wrong$(repeat ']' $n)]"; } > "$edge/element_$name.chi"
        { printf 'let a: List['; repeat 'soa []List[' $((n / 2)); echo "a$wrong$(repeat ']' $((n / 2)))] = 1"; } > "$edge/type_$name.chi"
        { printf 'let a: ['; repeat "${levels}(" $n; echo "1$wrong$(repeat ')' $n)]u8 = 1"; } > "$edge/length_$name.chi"
    done
done
{ repeat 'if a {\n' 255; repeat '}\n' 255; } | body blocks_if
{ repeat 'match a {\nA {\n' 127; repeat '}\n' 254; } | body blocks_match
{ repeat 'for a {\n' 200; printf 'a = f('; repeat "${levels}f(" 54; echo "1$(repeat ')' 54))"; repeat '}\n' 200; } | body blocks_mixed
{ repeat 'if a {\n' 255; repeat '} else if a {\n} else {\n}\n' 255; } | body blocks_else
{ printf 'let a = '; repeat 'not ' 256; repeat "($(repeat 'not ' 256)" 256; printf 'a'; repeat ')' 256; echo; } > "$edge/not_paren.chi"
# The end of the file everywhere in one program.
cat > "$edge/whole.txt" <<'END'
import b
export "s"
@noalloc
pub fn f[T](a: ref b.T, c: mut soa [4][]List[T],) -> Map[u8, i32] {
    var x: i32 = move y
    if not a.b[1]? == -2 {} else if b {
        a += b.c(mut a, S.C(1), S{a: 1, b: [1, 2]})
    } else {
        defer f(1)
    }
    for i in 0..n {}
    arena m(4) { }
    match move x {
        Some(v) {}
        b.S.C {}
    }
    drop b.f(1)?
    f(1)?
    if move x is Some(v) {
        drop f(mut a)
    } else if (a and b) is b.S.C {}
    return
}
struct S {
    a: i32
}
union U {
    A(i32)
}
type M = distinct f32
extern "b" fn h() -> i32
END
size=$(wc -c < "$edge/whole.txt")
i=1
while [ $i -le "$size" ]; do
    head -c $i "$edge/whole.txt" > "$edge/cut_$i.chi"
    i=$((i + 1))
done

# Random changes.
if [ "${1:-3000}" -gt 0 ]; then
    find .tools/tests -name '*.chi' -size -20 | sort > "$edge/sources"
    awk -v files="${1:-3000}" -v seed="${2:-1}" -v folder="$edge" '
function pick(n) { return 1 + int(rand() * n) }
# Reads a file and its tokens; each with what stands before it.
function load(file,    line, text, command, at, part, k) {
    text = ""
    while ((getline line < file) > 0) text = text line "\n"
    close(file)
    count = 0; at = 0
    command = "out/lex " file " 2>&1"
    while ((command | getline line) > 0) {
        split(line, part, " ")
        if (part[1] == "error") { count = 0; break }
        if (part[3] == "line" || part[3] == "comment") continue
        count++
        before[count] = substr(text, at + 1, part[1] - at)
        token[count] = substr(text, part[1] + 1, part[2])
        at = part[1] + part[2]
    }
    close(command)
    rest = substr(text, at + 1)
    return count > 1
}
function change(    kind, i, j, t) {
    kind = pick(9); i = pick(count); j = pick(count)
    if (kind == 1) { token[i] = " " }
    else if (kind == 2) { token[i] = token[i] " " token[i] }
    else if (kind == 3) { j = i < count ? i + 1 : i; t = token[i]; token[i] = token[j]; token[j] = t }
    else if (kind == 4) { t = token[i]; token[i] = token[j]; token[j] = t }
    else if (kind == 5) { token[i] = words[pick(size)] " " token[i] }
    else if (kind == 6) { token[i] = words[pick(size)] }
    else if (kind == 7) { before[i] = before[i] "\n" }
    else if (kind == 8) {
        # Joins a line with the one before: the next token that begins one.
        while (i < count && before[i] !~ /\n/) i++
        gsub(/\/\/[^\n]*/, "", before[i]); gsub(/\n/, " ", before[i])
    } else { token[i] = token[j] " " token[i] }
}
BEGIN {
    srand(seed)
    size = split("import struct union fn extern export pub type distinct resource let var if else for in arena match defer break continue return ref mut move soa and or not true false @noalloc None Some Ok drop is List Map Result Pool a b A B x 1 0.5 \"s\" \047c\047 ( ) [ ] { } , : . .. -> ? = += == < + - * / & | ^ ~ << >>", words, " ")
    while ((getline line < (folder "/sources")) > 0) sources[++total] = line
    for (n = 0; n < files; ) {
        name = sources[pick(total)]
        if (!load(name)) continue
        changes = pick(3)
        for (k = 0; k < changes; k++) change()
        out = folder "/random_" n ".chi"
        for (i = 1; i <= count; i++) printf "%s%s", before[i], token[i] > out
        printf "%s", rest > out
        close(out)
        n++
    }
    # As many short files of random pieces, in a function and at top level.
    # With "|" as a string, split would take an LF for a separator too.
    number = split("a|a.b|a[0]|f(1)|b.f(a)|a.b()|B{a: 1}|A.B|A.B(1)|b.A.B|A|(a)|[1, 2]|1|\"s\"|not|-|+|==|<|and|?|=|+=|(|)|[|]|{|}|{}|{\n|\n|\n|\n}|,|:|.|..|->|let a|var a|let|if|if a {|else|} else {|for|for a in|for {|in|arena m(1) {|match|match a {|A.B(a) {}|None {}|defer|defer f(|break|continue|return|move|mut|ref|move a|mut a.b|f(mut|f(move|fn|fn f(|fn f() {|a: i32|: List[i32]|: [2]|: soa|pub|@noalloc|@noalloc\n|import b\n|struct A {\n|union A {\n|type A = distinct|drop|drop f(1)|drop f(|f(a)?|if a is|if move a is|is|is None|is Some(a)|is None {}|Ok|: Result[|: Result[a]|extern \"a\"|export \"a\"|resource A", pieces, /[|]/)
    for (n = 0; n < files; n++) {
        out = folder "/random_pieces_" n ".chi"
        inside = pick(3) > 1
        if (pick(4) == 1) printf "import b\n" > out
        if (inside) printf "fn main() {\n" > out
        changes = pick(8)
        for (k = 0; k < changes; k++) printf "%s ", pieces[pick(number)] > out
        printf "\n" > out
        if (inside) printf "}\n" > out
        close(out)
    }
}'
fi

find "$edge" -name '*.chi' | sort > "$edge/files"
"${COMPARE:-test/parse.sh}" -l "$edge/files"
status=$?
if [ $status -ne 0 ]; then
    # The inputs are gone after this, so keep them for a look.
    mkdir -p out/edge
    cp -R "$edge" out/edge/
fi
exit $status
