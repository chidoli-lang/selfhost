#!/bin/sh
# Checks that the budget of 64 MiB always ends before the real stack does (11.4, 11.8). Run it in
# the sandbox, after build.sh.
#
#   --cc <cc>   another C compiler, or one with options, such as "clang -arch x86_64"
#   --no-run    only the reports, for a C compiler that builds for another machine
#
# The C compiler reports the real frame of every function (-fstack-usage). For a function of the
# program, the sum of its reports, each with 16 bytes more, may be four times its cost (11.8). The
# cost stands in the C at each call. The programs are the ones that test/compile.txt and
# test/programs have, and programs made here: many values that are needed at the same time, of each
# type, in functions that call themselves, that call each other in a circle, and that a small
# recursive function calls in one place, so that a C compiler would like to put them into it.
# These also run until their budget ends, which must be R0401 and not a crash.
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL

if [ "${1:-}" = --part ]; then
    # Some programs: a line for each function with a frame, `<sum> <4 x cost> <name> <file>`,
    # and a line `program` or `DIFFERS` for each file.
    shift
    part=$(mktemp -d "$STACK_TEMP/part.XXXXXX") || exit 1
    for file; do
        if ! out/compile "$file" > "$part/a.c" 2> "$part/message"; then
            # A test with errors.
            echo "none $file"
            continue
        fi
        rm -f "$part/a.su"
        # shellcheck disable=SC2086
        if ! $STACK_CC $STACK_FLAGS -c "$part/a.c" -o "$part/a.o" 2> "$part/message"; then
            echo "DIFFERS $file: C: $(head -n 1 "$part/message")"
            continue
        fi
        awk -v file="$file" '
            # A function without a report is not in the program: nothing calls it, or it does nothing.
            FILENAME == ARGV[1] {
                if ($1 == "#define" && $2 == "CHD_MAIN_COST") cost["chdu_main"] = $3
                if (match($0, /chd_enter\([0-9]+/)) {
                    n = substr($0, RSTART + 10, RLENGTH - 10)
                    match($0, /chdu_[A-Za-z0-9_]+\(/)
                    cost[substr($0, RSTART, RLENGTH - 1)] = n
                }
                next
            }
            {
                n = split($0, field, "\t")
                name = field[1]
                sub(/^.*:/, "", name)
                sub(/[ (].*$/, "", name)
                # A copy or a piece that the C compiler made has more after a point.
                sub(/\..*$/, "", name)
                sub(/^_/, "", name)
                if (field[3] !~ /^(static|dynamic,bounded)$/) print "DIFFERS " file ": " $0
                if (name ~ /^chd_/ || name == "main") next
                if (!(name in cost)) { print "DIFFERS " file ": no cost for " name; next }
                sum[name] += field[2] + 16
            }
            END {
                for (name in sum) {
                    print "frame", sum[name], 4 * cost[name], name, file
                    if (sum[name] > 4 * cost[name]) print "DIFFERS " file ": " name " uses " sum[name] " bytes, its cost is " cost[name]
                }
            }
        ' "$part/a.c" "$part/a.su"
        case $file in
        "$STACK_TEMP"/*)
            # shellcheck disable=SC2086
            if [ "$STACK_RUN" = yes ]; then
                $STACK_CC $STACK_FLAGS "$part/a.c" -o "$part/a" -lm 2> "$part/message"
                "$part/a" > /dev/null 2> "$part/message"
                got=$?
                [ $got -eq 101 ] && grep -q '^stop\[R0401\]' "$part/message" ||
                    echo "DIFFERS $file: exit code $got: $(head -n 1 "$part/message")"
            fi ;;
        esac
        echo "program $file"
    done
    exit 0
fi

STACK_CC=${CC:-clang}
STACK_RUN=yes
while [ $# -gt 0 ]; do
    case $1 in
    --cc) STACK_CC=$2; shift ;;
    --no-run) STACK_RUN=no ;;
    *) echo "compile_stack.sh: unknown argument $1" >&2; exit 2 ;;
    esac
    shift
done
STACK_TEMP=$(mktemp -d) || exit 1
STACK_FLAGS=$(test/c_flags.sh "$STACK_CC") || exit 1
export STACK_CC STACK_RUN STACK_FLAGS STACK_TEMP
trap 'rm -rf "${STACK_TEMP:?}"' EXIT
mkdir "$STACK_TEMP/made"

# made <type> <values> <shape>: `large` keeps this many values until its end.
#   self:   large calls itself, with all values needed after the call
#   circle: large, middle and small call each other
#   once:   small calls itself, and large in one place, which returns before the next round
made() {
    awk -v type="$1" -v count="$2" -v shape="$3" 'BEGIN {
        if (type == "bool") { first = "n % 3 == 0"; zero = "false" }
        else if (type ~ /^f/) { first = type "(n % 100)"; zero = "0.0" }
        else { first = type "(n % 100)"; zero = "0" }
        print "fn large(n: i64) -> " type " {"
        print "    let a0 = " first
        for (i = 1; i < count; i++) {
            if (type == "bool") print "    let a" i " = a" i - 1 " != (n % " i + 2 " == 1)"
            else if (type ~ /^f/) print "    let a" i " = a" i - 1 " * 0.5 + " i ".25"
            else print "    let a" i " = wrapping_add(wrapping_mul(a" i - 1 ", 7), " i % 100 ")"
        }
        # Nothing before this can be computed again later without all the others.
        if (shape == "self") print "    var sum = large(n + 1)"
        else if (shape == "circle") print "    var sum = middle(n + 1)"
        else print "    var sum = a" int(count / 2)
        for (i = 0; i < count; i++) {
            if (type == "bool") print "    sum = sum != (a" i " and n % " i + 3 " != 2)"
            else if (type ~ /^f/) print "    sum = sum * a" i " + 1.5"
            else print "    sum = wrapping_mul(sum, 31) ^ a" i
        }
        print "    return sum\n}"
        if (shape == "circle") {
            print "fn middle(n: i64) -> " type " {\n    return small(n + 1, " zero ")\n}"
            print "fn small(n: i64, last: " type ") -> " type " {\n    let x = large(n)\n    return select(n > 5, x, last)\n}"
        }
        if (shape == "once") {
            print "fn small(n: i64) -> i64 {"
            print "    if large(n) == " zero " {\n        print(n)\n    }"
            print "    return small(n + 1) + 1\n}"
            print "fn main() {\n    print(small(0))\n}"
        } else print "fn main() {\n    print(large(0))\n}"
    }' > "$STACK_TEMP/made/$3_$1_$2.chi"
}
for type in bool i8 i16 i32 i64 u8 u16 u32 u64 f32 f64; do
    for count in 10 100 400; do
        for shape in self circle once; do made $type $count $shape; done
    done
done
# Many parameters, which are in the frame of the caller, at several calls.
for type in u8 i64; do
    awk -v type=$type 'BEGIN {
        printf "fn many(n: i64"
        for (i = 0; i < 200; i++) printf ", a%d: %s", i, type
        print ") -> i64 {\n    if a7 == 9 {\n        return 1\n    }"
        for (k = 0; k < 3; k++) {
            printf "    let b%d = many(n + 1", k
            for (i = 0; i < 200; i++) printf ", a%d", (i + k) % 200
            print ")"
        }
        print "    return b0 + b1 + b2\n}\nfn main() {"
        printf "    print(many(0"
        for (i = 0; i < 200; i++) printf ", %d", (i == 7) ? 1 : i % 9 % 8
        print "))\n}"
    }' > "$STACK_TEMP/made/many_$type.chi"
done

{ cat test/compile.txt; find test/programs "$STACK_TEMP/made" -name '*.chi'; } | sort > "$STACK_TEMP/files"
tr '\n' '\0' < "$STACK_TEMP/files" | xargs -0 -n 10 -P 6 test/compile_stack.sh --part > "$STACK_TEMP/results"
grep '^DIFFERS' "$STACK_TEMP/results" | sort
files=$(wc -l < "$STACK_TEMP/files")
done=$(grep -c '^program' "$STACK_TEMP/results")
none=$(grep -c '^none' "$STACK_TEMP/results")
differ=$(grep -c '^DIFFERS' "$STACK_TEMP/results")
awk '$1 == "frame" { n++; if ($2 / $3 > most) { most = $2 / $3; line = $4 " in " $5 } }
    END { printf "functions with a frame %d, the largest part of four times the cost: %.2f, %s\n", n, most, line }' \
    "$STACK_TEMP/results" | sed "s|$STACK_TEMP/||"
echo "files $((files)), programs $done, with errors $none, differ $differ"
frames=$(grep -c '^frame' "$STACK_TEMP/results")
[ "$differ" -eq 0 ] && [ "$frames" -gt 0 ] && [ $((done + none)) -eq "$files" ]
