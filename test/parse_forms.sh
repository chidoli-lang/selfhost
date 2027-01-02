#!/bin/sh
# Compares the errors of out/parse with the official compiler on a complete grid
# for the syntax of section 37: every expression in every place where one, a
# source or a call can stand, with everything after it, `is` and a pattern above
# all. Run it in the sandbox, after build.sh:
#   test/parse_forms.sh [-s <k>/<n>]
# With `-s`, only one of n shares of the programs. COMPARE is another script for
# the comparison: test/format.sh.
set -u
cd "$(dirname "$0")/.."
LC_ALL=C
export LC_ALL
share=1/1
if [ "${1:-}" = -s ]; then share=${2:-}; fi
forms=$(mktemp -d) || exit 1
trap 'rm -rf "${forms:?}"' EXIT

awk -v folder="$forms" 'BEGIN {
    heads = split("if|if move|} else if|for|for i in|match|match move|let a =|a =|return|drop|drop move|defer|defer drop|f(|f(move|f(mut|", head, "|")
    values = split("a|a.b|a[0]|a[0](1)|a?[0]|f(1)|f(1)?|b.f(1)|(f(1))|(f(1))?|a?|None|Ok|A.B(1)|A{a: 1}|1|-a|not a|a + b|a + f(1)|f(1) + a|a == b|a and f(1)|f(1) or a|(a and b)|(a == b)|if|f(|is|(a)(1)|f(1)(1)|(a)[0](1)|a? a|a? ?|a? .b|f(1)? a|A{a: 1}(1)|A.B(1)(1)|1(1)|[a](1)|-a[0](1)|not a[0](1)|a + b[0](1)|a[0](1) + b|f(a[0](1))|f(mut a[0](1))|f(mut (a)[0](1))|f(mut a? b)|f(move a[0](1))|f(a? b)|a[defer].f(1)|a[mut].f(1)|a[if].f(1)|a[is].f(1)|a[a < b < c].f(1)|a[].f(1)|a[1 1].b.f(1)|f(drop).f(1)|f(1)[let].b.f(1)|(a[match]).f(1)|a[b.f(1)].f(1)|a[0](1).f(1)", value, "|")
    tails = split("| {|\n{|\n    {\n}| {}| is None {}| is Some(a) {}| is b.A.B(a) {}| is A.B {}|\nis None {}| is\nNone {}| is None\n{}| is None {} else {}| is None {}\nelse {}| is None {} else if a {}| is None { a = 1 }| is None and a {}| is None\nand a {}| is None or a {}| is None is None {}| is None == a {}| is None + 1 {}| is None? {}| is None return| is Some() {}| is Some(1) {}| is Some(a, b) {}| is {}| is not None {}| is 1 {}| is (None) {}| is None)| is None| and a is None {}| or a {}| == a is None {}| + a is None {}|)| = 1| return| a|? {}|?|, 1)", tail, "|")
    for (i = 1; i <= heads; i++) for (j = 1; j <= values; j++) for (k = 1; k <= tails; k++) {
        out = folder "/form_" i "_" j "_" k ".chi"
        printf "import b\nfn main() {\n%s%s %s%s\n}\n", head[i] ~ /^}/ ? "if a {\n" : "", head[i], value[j], tail[k] > out
        close(out)
    }
}' < /dev/null

find "$forms" -name '*.chi' | sort | sh test/share.sh "$share" > "$forms/files"
[ -s "$forms/files" ] || exit 2
"${COMPARE:-test/parse.sh}" -l "$forms/files"
status=$?
if [ $status -ne 0 ]; then
    # The inputs are gone after this, so keep them for a look.
    mkdir -p out/edge
    cp -R "$forms" out/edge/
fi
exit $status
