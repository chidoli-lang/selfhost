#!/bin/sh
# Builds the C of out/compile as 11.8 says, and checks that no frame is larger than its cost allows. out/compile writes the
# C once, with marks that CHD_ATTEMPT gives a meaning, and never sees a frame. So the choice is made here:
#
#   1  the functions to inline are parts of those that call them. Only if there are any, and without a diagnostic
#   2  the C compiler may do what it wants with all functions
#   3  each function stays alone
#   4  as 3, and each function that is still too large is not optimized
#
#   cc.sh [--library] [--attempt <file>] <file.c> -o <result>
#
#   --library          makes an object file (35.10), not a program
#   --attempt <file>   writes the number of the attempt that was taken to this file, and the frames after it
#
# CC is the C compiler. An attempt is taken if each function of the program passes; the exit code is 3 if none is.
set -u
library=no
taken=
while :; do
    case ${1:-} in
    --library) library=yes ;;
    --attempt) taken=$2; shift ;;
    *) break ;;
    esac
    shift
done
if [ $# -ne 3 ] || [ "$2" != -o ]; then
    echo "usage: cc.sh [--library] [--attempt <file>] <file.c> -o <result>" >&2
    exit 2
fi
here=$(dirname "$0")
cc=${CC:-clang}
flags=${CC_FLAGS:-$("$here/test/c_flags.sh" "$cc")} || exit 1
[ $library = no ] || flags="$flags -fPIC"
temp=$(mktemp -d) || exit 1
trap 'rm -rf "${temp:?}"' EXIT

# try <attempt> <file.c> <number for CHD_ATTEMPT>: gives 0 if this attempt is taken.
try() {
    rm -f "$temp/a.o" "$temp/a.su" "$temp/frames"
    # shellcheck disable=SC2086
    $cc $flags "-DCHD_ATTEMPT=$3" -c "$2" -o "$temp/a.o" 2> "$temp/message" || return 1
    [ "$1" -ne 1 ] || [ ! -s "$temp/message" ] || return 1
    # Without reports nothing is checked, whatever the C compiler says.
    [ -s "$temp/a.o" ] && [ -s "$temp/a.su" ] || {
        echo "cc.sh: no object file, or no report of the frames (-fstack-usage)" >> "$temp/message"
        return 1
    }
    LC_ALL=C awk -v "inside=$(($3 == 1))" -f "$here/frames.awk" "$2" "$temp/a.su" > "$temp/frames" || return 1
    ! grep -q '^fails\|^wrong' "$temp/frames"
}
attempt=1
grep -q '^CHD_INSIDE ' "$1" && try 1 "$1" 1 || {
    attempt=2
    try 2 "$1" 2
} || {
    attempt=3
    try 3 "$1" 3
} || {
    attempt=4
    # An error in the C, not a large frame.
    [ -s "$temp/frames" ] || { cat "$temp/message" >&2; exit 3; }
    awk -v list="$(sed -n 's/^fails //p' "$temp/frames" | tr '\n' ' ')" '
        BEGIN {
            n = split(list, names, " ")
            for (i = 1; i <= n; i++) slow[names[i]] = 1
            print "#ifdef __clang__\n#define CHD_SLOW __attribute__((optnone))\n#else\n#define CHD_SLOW __attribute__((optimize(\"O0\")))\n#endif"
        }
        /^(CHD_[A-Z]+|static) .*chd[gu]_[A-Za-z0-9_]+\(/ {
            match($0, /chd[gu]_[A-Za-z0-9_]+\(/)
            if (substr($0, RSTART, RLENGTH - 1) in slow) print "CHD_SLOW"
        }
        { print }
    ' "$1" > "$temp/a.c"
    try 4 "$temp/a.c" 3
} || {
    cat "$temp/message" >&2
    grep '^fails\|^wrong' "$temp/frames" >&2
    exit 3
}
cat "$temp/message" >&2
[ -z "$taken" ] || { echo "$attempt"; cat "$temp/frames"; } > "$taken"
if [ $library = yes ]; then
    cp "$temp/a.o" "$3"
else
    $cc -pthread "$temp/a.o" -o "$temp/a" -lm && [ -s "$temp/a" ] || {
        echo "cc.sh: the program was not linked" >&2
        exit 3
    }
    # A new file: macOS kills a program whose file was written over after it ran once.
    [ ! -f "$3" ] || rm -f "$3"
    cp "$temp/a" "$3"
fi
