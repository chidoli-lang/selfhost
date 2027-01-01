#!/bin/sh
# Compares out/compile with the official compiler on tests in which one word was changed (test/change.awk). Run
# it in the sandbox, after build.sh:
#
#   test/changed.sh [-m] [-s <k>/<n>] [<number of changes of each test> [<first seed>]]
#
# It takes the tests of test/compile.txt that are about results, options and what may be done with them, and that
# have no error: beside another error in the same function, either of the two may be reported (13.3).
#
#   -m           programs of several modules: the tests for them, changed in one file, and all tests of one file
#                without an error, split into three modules (test/split.awk) and then changed. With 0 changes, all
#                tests of one file are only split, those with errors too
#   -s <k>/<n>   only one of n shares (test/share.sh)
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL
modules=no
share=1/1
while [ $# -gt 0 ]; do
    case $1 in
    -m) modules=yes ;;
    -s) share=$2; shift ;;
    *) break ;;
    esac
    shift
done
times=${1:-2}
seed=${2:-1}
EDGE_CC=${CC:-clang}
EDGE_FLAGS=$(test/c_flags.sh "$EDGE_CC") || exit 1
EDGE_TEMP=$(mktemp -d) || exit 1
export EDGE_CC EDGE_FLAGS EDGE_TEMP
trap 'rm -rf "${EDGE_TEMP:?}"' EXIT
mkdir "$EDGE_TEMP/made"

# The name of a program has the number of its seed, so it can be made again.
make_programs() {
    while read -r file; do
        number=$((number + 1))
        made=$EDGE_TEMP/made/changed_${number}_$(basename "$file" .chi)
        if [ $modules = no ]; then
            awk -v seed=$number -f test/change.awk "$file" > "$made.chi"
            continue
        fi
        mkdir "$made"
        if [ -d "$file" ]; then cp "$file/"*.chi "$made"
        else awk -v seed=$number -v folder="$made" -f test/split.awk "$file"; fi
        [ "$times" -gt 0 ] || continue
        # One of its files, by the number.
        part=$(find "$made" -name '*.chi' -size +0 | sort | awk -v n=$number '{ file[NR] = $0 } END { print file[n % NR + 1] }')
        awk -v seed=$number -f test/change.awk "$part" > "$EDGE_TEMP/part" && mv "$EDGE_TEMP/part" "$part"
    done
}
# The official compiler v0.6.0 gives E4030 at the module name of `b.World{...}`, and E4008 at the second name. By 23.12
# both stand at the second name, so these two tests cannot be split.
not_known() {
    grep -v '/pool_struct_lit_.*_e4030\.chi$'
}
without_errors() {
    while read -r file; do
        main=$file
        [ ! -d "$file" ] || main=$file/main.chi
        grep -q 'expect: compile-error' "$main" || echo "$file"
    done
}
case "$modules $times" in
"no "*) grep -E '/37/|[/_](try|result|option|match|ok|none|some|checked|union|handle|defer)_' test/compile.txt | grep '\.chi$' | without_errors ;;
"yes 0") grep '\.chi$' test/compile.txt | not_known ;;
*) not_known < test/compile.txt | without_errors ;;
esac > "$EDGE_TEMP/all"
test/share.sh "$share" < "$EDGE_TEMP/all" > "$EDGE_TEMP/tests" || exit 2
number=$((seed + 100000 * ${share%/*}))
make_programs < "$EDGE_TEMP/tests"
time=1
while [ $time -lt "$times" ]; do
    make_programs < "$EDGE_TEMP/tests"
    time=$((time + 1))
done
find "$EDGE_TEMP/made" -mindepth 1 -maxdepth 1 | sort > "$EDGE_TEMP/files"
tr '\n' '\0' < "$EDGE_TEMP/files" | xargs -0 -n 1 -P 4 test/compile_edge.sh --part > "$EDGE_TEMP/results"
# What this compiler does not take in is no difference.
grep '^DIFFERS' "$EDGE_TEMP/results" | grep -Ev ' unsupported [0-9]* [0-9]* [a-z_]*( [a-z_0-9]*\.chi)? *$' > "$EDGE_TEMP/differ"
sort "$EDGE_TEMP/differ"
if [ -n "${KEEP:-}" ]; then
    mkdir -p "$KEEP"
    sed 's/^DIFFERS \([^:]*\):.*/\1/' "$EDGE_TEMP/differ" | while read -r name; do cp -R "$EDGE_TEMP/made/$name" "$KEEP"; done
fi
files=$(wc -l < "$EDGE_TEMP/files")
results=$(wc -l < "$EDGE_TEMP/results")
differ=$(wc -l < "$EDGE_TEMP/differ")
grep -v '^DIFFERS' "$EDGE_TEMP/results" | sort | uniq -c
echo "programs $((files)), results $((results)), differ $((differ))"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
