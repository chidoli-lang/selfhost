#!/bin/sh
# Compares the tree with the official compiler as parens.sh does, on programs with
# random mixtures of all operators: the test files have hardly any of them (a
# parser with `|` and `^` or with `<<` and `+` at one precedence passes there).
# Every order of integer operators has a type, so this generator knows no
# precedence. Half of the programs have shifts and u64, half `-` before an operand
# and i64: a shift needs an unsigned amount, and `-` a signed operand. Run it in the sandbox, after build.sh:
#   test/parens_edge.sh [number of programs] [seed]
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
edge=$(mktemp -d) || exit 1
trap 'rm -rf "${edge:?}"' EXIT

awk -v files="${1:-100}" -v seed="${2:-1}" -v folder="$edge" '
function pick(n) { return 1 + int(rand() * n) }
# A line may end after an operator, but in a list it needs a final comma.
function blank(depth) { return depth == top && pick(12) == 1 ? "\n            " : " " }
function unary(    t) {
    t = ""
    while (pick(5) == 1) t = t (integer == "i64" && pick(2) == 1 ? "-" : "~")
    return t
}
function operand(depth,    k) {
    k = pick(depth > 0 ? 12 : 7)
    if (k <= 5) return substr("abcde", k, 1)
    if (k == 6) return "p.x"
    # A literal on the left of a u64 would be an i64.
    if (k == 7) return integer == "i64" ? "" pick(9) : "u64(" pick(9) ")"
    if (k == 8) return "xs[" number(depth - 1) "]"
    if (k == 9) return "g(" number(depth - 1) ", " number(depth - 1) ")"
    if (k == 10) return "P{x: " number(depth - 1) "}.x"
    if (k == 11) return "select(" truth(depth - 1) ", a, b)"
    return "(" number(depth - 1) ")"
}
# Two unary operators in a row are apart: `--` is an error.
function apart(t) { while (gsub(/--/, "- -", t)) {} return t }
function number(depth,    t, n) {
    t = apart(unary()) operand(depth)
    for (n = pick(5) - 1; n > 0; n--) t = t " " numeric[pick(integer == "i64" ? 8 : 10)] blank(depth) apart(unary()) operand(depth)
    return t
}
function term(depth,    t, k) {
    t = ""
    while (pick(3) == 1) t = t "not "
    k = pick(6)
    if (k == 1) return t "s"
    if (k == 2) return t "s == r"
    if (k == 3) return t "h(" truth(depth - 1) ")"
    return t number(depth) " " compare[pick(6)] " " number(depth)
}
function truth(depth,    t, n) {
    if (depth < 0) return "r"
    t = term(depth)
    for (n = pick(4) - 1; n > 0; n--) t = t (pick(2) == 1 ? " and" : " or") blank(depth) term(depth)
    return t
}
BEGIN {
    srand(seed)
    split("+ - * / % & | ^ << >>", numeric, " ")
    split("== != < > <= >=", compare, " ")
    for (n = 0; n < files; n++) {
        out = folder "/program_" n ".chi"
        integer = n % 2 ? "i64" : "u64"
        print "struct P {\n    x: " integer "\n}\n\nfn g(a: " integer ", b: " integer ") -> " integer " {\n    return a\n}\n\nfn h(s: bool) -> bool {\n    return s\n}\n" > out
        parameters = "(a: T, b: T, c: T, d: T, e: T, r: bool, s: bool, p: P, xs: ref []T)"
        gsub(/T/, integer, parameters)
        for (k = 0; k < 40; k++) {
            print "fn number_" k parameters " -> " integer " {" > out
            top = 2
            print "    return " number(top) "\n}\n" > out
            print "fn truth_" k parameters " -> bool {" > out
            top = 1
            print "    return " truth(top) "\n}\n" > out
        }
        print "fn main() {}" > out
        close(out)
    }
}'
find "$edge" -name '*.chi' | sort > "$edge/files"
xargs test/parens.sh < "$edge/files" | sed "s#$edge/##" > "$edge/results"
cat "$edge/results"
# All of them must have been compared.
grep -q "^programs $((${1:-100})), results $((${1:-100})), differ 0$" "$edge/results" && ! grep -Eq 'does not build|TOO DEEP' "$edge/results"
status=$?
if [ $status -ne 0 ]; then
    mkdir -p out/edge
    cp "$edge"/*.chi out/edge/
fi
exit $status
