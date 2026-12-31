#!/bin/sh
# Compares out/compile with the tests of the official compiler (docs/compiler.md). Run it
# in the sandbox, after build.sh. Without -l: every test in .tools/tests.
#
#   -l <list>    only the tests named in this file, one in a line
#   -s <k>/<n>   only one of n shares, 1 to n, of about the same time. Together they are all tests
#   --cc <cc>    another C compiler for the programs
#   --sanitize   builds and runs each program a second time, with the sanitizers for
#                addresses and undefined behavior
#   --update     writes the tests that are the same to test/compile.txt
#
# A test is a file, or a directory with several modules. Its header says what is
# expected (15.2): errors by code, line, column, order and number, programs by standard
# output, exit code and the place of the stop. A test in test/compile.txt was the same
# before, so it must not be `unsupported`.
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL

# Builds and runs $part/a.c with the flags given after the kind; sets `problem`.
run_program() {
    kind=$1
    shift
    problem=
    # shellcheck disable=SC2086
    if ! $COMPILE_CC $COMPILE_FLAGS "$@" "$part/a.c" -o "$part/a" -lm 2> "$part/message"; then
        problem="C: $(head -n 1 "$part/message")"
        return
    fi
    if [ -s "$part/message" ]; then
        problem="a warning for the C: $(head -n 1 "$part/message")"
        return
    fi
    # A wrong program may run or write forever.
    (ulimit -t 60 -f 200000; exec "$part/a") > "$part/stdout" 2> "$part/stderr"
    got=$?
    status=0
    [ "$kind" = run ] || status=101
    if [ $got -ne $status ]; then
        problem="exit code $got: $(head -n 1 "$part/stderr")"
    elif ! cmp -s "$part/text" "$part/stdout"; then
        problem="other output: $(diff "$part/text" "$part/stdout" | sed -n 2p)"
    else
        # `stop[R0101] file:3:4: text` as `stop[R0101] 3 4`.
        FILE=$file awk '{
            rest = substr($0, 14 + length(ENVIRON["FILE"]))
            split(rest, place, ":")
            if (index($0, ENVIRON["FILE"] ":") == 13) print substr($0, 1, 11), place[1], place[2]
            else print
        }' "$part/stderr" > "$part/place"
        cmp -s "$part/want" "$part/place" ||
            problem="expected $(cat "$part/want"), got $(head -n 1 "$part/place")"
    fi
}

if [ "${1:-}" = --part ]; then
    # Some of the tests: one line of result for each.
    shift
    part=$(mktemp -d "$COMPILE_TEMP/part.XXXXXX") || exit 1
    for file; do
        if [ -d "$file" ]; then
            echo "unsupported module $file"
            continue
        fi
        out/compile "$file" > "$part/a.c" 2> "$part/message"
        got=$?
        if [ $got -eq 3 ]; then
            read -r word line column feature rest < "$part/a.c"
            case "$word $line$column" in
            "unsupported "*[!0-9]* | "unsupported ") word= ;;
            esac
            if [ "$word" = unsupported ] && [ -n "$feature" ] && [ -z "$rest" ]; then
                echo "unsupported $feature $file"
            else
                echo "DIFFERS $file: exit code 3, but $(head -n 1 "$part/a.c")"
            fi
            continue
        fi
        : > "$part/want"
        : > "$part/text"
        kind=$(awk -v want="$part/want" -v text="$part/text" -f test/header.awk "$file")
        problem=
        case "$kind $got" in
        "error 1")
            cmp -s "$part/want" "$part/a.c" ||
                problem="expected $(tr '\n' ',' < "$part/want") got $(head -n 21 "$part/a.c" | tr '\n' ',')" ;;
        "stop 0" | "run 0")
            run_program "$kind"
            if [ -z "$problem" ] && [ "$COMPILE_SANITIZE" = yes ]; then
                run_program "$kind" -g -fsanitize=undefined,address,float-cast-overflow -fno-sanitize-recover=all
                [ -z "$problem" ] || problem="sanitizers: $problem"
            fi ;;
        *)
            problem="a test for $kind, but exit code $got: $(cat "$part/a.c" "$part/message" | head -n 1)" ;;
        esac
        if [ -n "$problem" ]; then
            echo "DIFFERS $file: $problem"
        else
            echo "same $kind $file"
        fi
    done
    exit 0
fi

COMPILE_CC=${CC:-clang}
COMPILE_SANITIZE=no
list=
share=
update=no
while [ $# -gt 0 ]; do
    case $1 in
    -l) list=$2; shift ;;
    -s) share=$2; shift ;;
    --cc) COMPILE_CC=$2; shift ;;
    --sanitize) COMPILE_SANITIZE=yes ;;
    --update) update=yes ;;
    *) echo "compile.sh: unknown argument $1" >&2; exit 2 ;;
    esac
    shift
done
COMPILE_FLAGS=$(test/c_flags.sh "$COMPILE_CC") || exit 1
COMPILE_TEMP=$(mktemp -d) || exit 1
export COMPILE_CC COMPILE_SANITIZE COMPILE_FLAGS COMPILE_TEMP
trap 'rm -rf "${COMPILE_TEMP:?}"' EXIT
temp=$COMPILE_TEMP

if [ -n "$list" ]; then
    cp "$list" "$temp/files"
else
    find .tools/tests -mindepth 2 -maxdepth 2 \( -name '*.chi' -o -type d \) | sort > "$temp/files"
fi
if [ -n "$share" ]; then
    case $share in
    [1-9]/[1-9] | [1-9]/[1-9][0-9] | [1-9][0-9]/[1-9][0-9]) ;;
    *) echo "compile.sh: wrong share $share" >&2; exit 2 ;;
    esac
    [ "${share%/*}" -le "${share#*/}" ] || { echo "compile.sh: wrong share $share" >&2; exit 2; }
    awk -v k="${share%/*}" -v n="${share#*/}" 'NR % n == k % n' "$temp/files" > "$temp/share"
    mv "$temp/share" "$temp/files"
fi
tr '\n' '\0' < "$temp/files" | xargs -0 -n 20 -P 5 test/compile.sh --part > "$temp/first"

# What the lists say about a test that is unsupported.
awk '
    FILENAME == ARGV[1] { if ($1 == "finished") finished = $2; else if ($1 != "#") step[$1] = $2; next }
    FILENAME == ARGV[2] { before[$1] = 1; next }
    $1 != "unsupported" { print; next }
    !($2 in step) { print "DIFFERS " $3 ": unsupported, but " $2 " is not in test/features.txt"; next }
    step[$2] != "never" && step[$2] + 0 <= finished + 0 { print "DIFFERS " $3 ": unsupported " $2 ", which is taken in"; next }
    $3 in before { print "DIFFERS " $3 ": unsupported " $2 ", but it was the same before"; next }
    { print }
' test/features.txt test/compile.txt "$temp/first" > "$temp/results"

# A line of test/compile.txt without its test would hide that the test is no longer compared.
while read -r file; do
    [ -e "$file" ] || echo "DIFFERS $file: in test/compile.txt, but there is no such test"
done < test/compile.txt > "$temp/gone"
gone=$(wc -l < "$temp/gone")

sort "$temp/gone" "$temp/results" | grep '^DIFFERS'
echo "unsupported, by feature and its step:"
awk 'NR == FNR { step[$1] = $2; next } $1 == "unsupported" { n[$2]++ }
    END { for (f in n) printf "%6d %s (%s)\n", n[f], f, step[f] }' test/features.txt "$temp/results" | sort -k1,1nr -k2
count() { grep -c "^$1" "$temp/results"; }
echo "the same: $(count 'same error') error tests, $(count 'same stop') stop tests, $(count 'same run') run tests"
files=$(wc -l < "$temp/files")
results=$(wc -l < "$temp/results")
differ=$(count DIFFERS)
echo "tests $((files)), results $((results)), the same $(count same), unsupported $(count unsupported), different $differ, gone $((gone))"

sed -n 's/^same [a-z]* //p' "$temp/results" | sort > "$temp/same"
new=$(sort test/compile.txt | comm -13 - "$temp/same" | wc -l)
[ "$new" -eq 0 ] || echo "$((new)) tests are the same and not yet in test/compile.txt"
if [ $update = yes ] && [ -z "$list$share" ]; then
    cp "$temp/same" test/compile.txt
fi
[ "$differ" -eq 0 ] && [ "$gone" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
