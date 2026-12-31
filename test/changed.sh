#!/bin/sh
# Compares out/compile with the official compiler on tests in which one word was changed (test/change.awk). Run
# it in the sandbox, after build.sh: test/changed.sh [<number of changes of each test> [<first seed>]]. It takes the tests of
# test/compile.txt that are about results, options and what may be done with them, and that have no error: beside
# another error in the same function, either of the two may be reported (13.3).
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL
times=${1:-2}
seed=${2:-1}
EDGE_CC=${CC:-clang}
EDGE_FLAGS=$(test/c_flags.sh "$EDGE_CC") || exit 1
EDGE_TEMP=$(mktemp -d) || exit 1
export EDGE_CC EDGE_FLAGS EDGE_TEMP
trap 'rm -rf "${EDGE_TEMP:?}"' EXIT
mkdir "$EDGE_TEMP/made"
grep -E '/37/|[/_](try|result|option|match|ok|none|some|checked|union|handle|defer)_' test/compile.txt |
    tr '\n' '\0' | xargs -0 grep -L 'expect: compile-error' > "$EDGE_TEMP/tests"
number=$seed
while read -r file; do
    for time in $(seq "$times"); do
        number=$((number + 1))
        awk -v seed=$number -f test/change.awk "$file" > "$EDGE_TEMP/made/changed_${number}_$(basename "$file")"
    done
done < "$EDGE_TEMP/tests"
find "$EDGE_TEMP/made" -name '*.chi' | sort > "$EDGE_TEMP/files"
tr '\n' '\0' < "$EDGE_TEMP/files" | xargs -0 -n 1 -P 4 test/compile_edge.sh --part > "$EDGE_TEMP/results"
# What this compiler does not take in is no difference.
grep '^DIFFERS' "$EDGE_TEMP/results" | grep -v ' unsupported [0-9]* [0-9]* [a-z_]* *$' > "$EDGE_TEMP/differ"
sort "$EDGE_TEMP/differ"
if [ -n "${KEEP:-}" ]; then
    mkdir -p "$KEEP"
    sed 's/^DIFFERS \([^:]*\):.*/\1/' "$EDGE_TEMP/differ" | while read -r name; do cp "$EDGE_TEMP/made/$name" "$KEEP"; done
fi
files=$(wc -l < "$EDGE_TEMP/files")
results=$(wc -l < "$EDGE_TEMP/results")
differ=$(wc -l < "$EDGE_TEMP/differ")
grep -v '^DIFFERS' "$EDGE_TEMP/results" | sort | uniq -c
echo "programs $((files)), results $((results)), differ $((differ))"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
