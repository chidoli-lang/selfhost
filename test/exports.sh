#!/bin/sh
# Compares what out/compile says about exported functions (35) with the official compiler: the errors of a check, and
# where there are none the header and whether the C of the library can be built. Run it in the sandbox, after build.sh.
#
# From a program with errors the declarations with an error are taken out until it has none, so that there is a header
# and C for it too.
#
# The programs are all tests with an export, and the grids of test/grids_exports.sh and test/grids_noalloc.sh. What a library does is compared by
# test/library.sh.
#
#   -s <k>/<n>   only one of n shares (test/share.sh)
#
# COMPILE is another compiler to test than out/compile.
set -u
cd "$(dirname "$0")/.." || exit 1
LC_ALL=C
export LC_ALL
compile=${COMPILE:-out/compile}

if [ "${1:-}" = --part ]; then
    shift
    part=$(mktemp -d "$EXPORTS_TEMP/part.XXXXXX") || exit 1
    # right <file>: compares what both make of a file without an error.
    right() {
        .tools/chidoli check --c-header "$1" > "$part/want" 2>&1
        "$compile" --header "$1" > "$part/got" 2>&1
        if ! cmp -s "$part/want" "$part/got"; then
            echo "the header: $(diff "$part/want" "$part/got" | head -n 4 | tr '\n' ' ')"
        elif ! grep -q '^export' "$1"; then
            # No library: both give an empty header.
            :
        elif ! "$compile" --library "$1" > "$part/a.c" 2>&1; then
            echo "no C: $(head -n 1 "$part/a.c")"
        elif ! CC=$EXPORTS_CC CC_FLAGS=$EXPORTS_FLAGS ./cc.sh --library "$part/a.c" -o "$part/a.o" > "$part/message" 2>&1 ||
            [ -s "$part/message" ]; then
            echo "C: $(head -n 1 "$part/message")"
        fi
    }
    for file; do
        main=$file
        [ ! -d "$file" ] || main=$file/main.chi
        problem=
        .tools/chidoli check "$main" > /dev/null 2> "$part/message"
        MAIN=$main awk -f test/places.awk "$part/message" > "$part/want"
        "$compile" --check "$main" > "$part/got" 2>&1
        kind=errors
        if grep -q '^unsupported' "$part/got"; then
            kind="not taken in"
        elif ! cmp -s "$part/want" "$part/got"; then
            problem=$(diff "$part/want" "$part/got" | head -n 4 | tr '\n' ' ')
        elif [ ! -s "$part/want" ]; then
            kind=right
            problem=$(right "$main")
        elif ! grep -qv '^error E[345]' "$part/want"; then
            rm -rf "$part/rest"
            mkdir "$part/rest"
            if [ -d "$file" ]; then cp "$file"/*.chi "$part/rest"; else cp "$file" "$part/rest/main.chi"; fi
            rest=$part/rest/main.chi
            before=0
            # Each round takes at least one declaration away.
            while [ "$(wc -l < "$rest")" -ne "$before" ]; do
                before=$(wc -l < "$rest")
                .tools/chidoli check "$rest" > /dev/null 2> "$part/message" && break
                MAIN=$rest awk -f test/places.awk "$part/message" > "$part/places"
                awk '
                    FILENAME == ARGV[1] { if (NF == 4) wrong[$3] = 1; next }
                    { line[FNR] = $0; n = FNR }
                    # A mark belongs to the declaration after it.
                    /^[a-z@]/ { if (!marked) first = FNR; marked = /^@/ }
                    { of[FNR] = first }
                    FNR in wrong { out[first] = 1 }
                    END { for (i = 1; i <= n; i++) if (!(of[i] in out)) print line[i] }
                ' "$part/places" "$rest" > "$part/less"
                cp "$part/less" "$rest"
            done
            if .tools/chidoli check "$rest" > /dev/null 2>&1 && grep -q '^export' "$rest"; then
                kind="errors, and the same right"
                problem=$(right "$rest")
            fi
        fi
        # What is right at the end: the program itself, or the rest of it.
        case $kind in right) rest=$main ;; "errors, and the same right") ;; *) rest=/dev/null ;; esac
        if awk '/^@noalloc/ { marked = 1; next } marked && /^(pub )?export "/ { found = 1 } /^[a-z]/ { marked = 0 } END { exit !found }' "$rest"; then
            kind="$kind, with a marked export"
        fi
        if [ -n "$problem" ]; then echo "DIFFERS $file: $problem"; else echo "same $kind"; fi
    done
    exit 0
fi

share=1/1
while [ $# -gt 0 ]; do
    case $1 in
    -s) share=$2; shift ;;
    *) echo "exports.sh: unknown argument $1" >&2; exit 2 ;;
    esac
    shift
done
EXPORTS_CC=${CC:-clang}
EXPORTS_FLAGS=$(test/c_flags.sh "$EXPORTS_CC") || exit 1
EXPORTS_TEMP=$(mktemp -d) || exit 1
export EXPORTS_CC EXPORTS_FLAGS EXPORTS_TEMP
trap 'rm -rf "${EXPORTS_TEMP:?}"' EXIT
mkdir "$EXPORTS_TEMP/made"
test/grids_exports.sh "$EXPORTS_TEMP/made" || exit 1
# Other programs than in test/compile_edge.sh: all have exports, most of them one with `@noalloc`.
test/grids_noalloc.sh "$EXPORTS_TEMP/made" 100 1000 1 || exit 1
# They have no exports, and taking out one function after the other would need 45,000 rounds.
rm "$EXPORTS_TEMP"/made/noalloc_chain_*
{ while read -r file; do
      main=$file
      [ ! -d "$file" ] || main=$file/main.chi
      if grep -q '^export' "$main"; then echo "$file"; fi
  done < test/compile.txt
  # A folder with a main file is a program; the others only hold modules.
  find "$EXPORTS_TEMP/made" -mindepth 1 -maxdepth 1 | while read -r file; do
      if [ ! -d "$file" ] || [ -e "$file/main.chi" ]; then echo "$file"; fi
  done; } | sort > "$EXPORTS_TEMP/all"
test/share.sh "$share" < "$EXPORTS_TEMP/all" > "$EXPORTS_TEMP/files" || exit 2
tr '\n' '\0' < "$EXPORTS_TEMP/files" | xargs -0 -n 20 -P 4 test/exports.sh --part > "$EXPORTS_TEMP/results"
grep '^DIFFERS' "$EXPORTS_TEMP/results" | sort
files=$(wc -l < "$EXPORTS_TEMP/files")
results=$(wc -l < "$EXPORTS_TEMP/results")
differ=$(grep -c '^DIFFERS' "$EXPORTS_TEMP/results")
grep -v '^DIFFERS' "$EXPORTS_TEMP/results" | sort | uniq -c
echo "programs $((files)), results $((results)), differ $differ"
[ "$differ" -eq 0 ] && [ "$files" -gt 0 ] && [ "$files" -eq "$results" ]
