#!/bin/sh
# Checks that out/compile refuses what is no source file with exit code 2, as the official compiler does (12.2, 12.3,
# 23.2), and that it ends at all. Run it in the sandbox, after build.sh. COMPILE is another compiler to test.
set -u
cd "$(dirname "$0")/.." || exit 1
chidoli=$PWD/.tools/chidoli
places=$PWD/test/places.awk
compile=${COMPILE:-out/compile}
case $compile in /*) ;; *) compile=$PWD/$compile ;; esac
temp=$(mktemp -d) || exit 1
trap 'rm -rf "${temp:?}"' EXIT
cd "$temp" || exit 1

right='fn main() {\n}\n'
printf "$right" > right.chi
printf "$right" > right.txt
printf "$right" > .chi
printf "$right" > chi
mkdir folder.chi
printf "$right" > folder.chi/inside
printf "$right" > folder.chi/.chi
# Nobody writes to it, so who opens it waits.
mkfifo pipe.chi
ln -s pipe.chi link_to_pipe.chi
ln -s right.chi link_to_right.chi
ln -s right.chi link_to_right
for name in pipe link_to_pipe folder gone link_to_right; do
    printf "import $name\n$right" > "imports_$name.chi"
done

differ=0
# expect <exit code> <file>
expect() {
    for which in "$chidoli check" "$compile --check"; do
        # shellcheck disable=SC2086
        perl -e 'alarm 20; exec @ARGV' $which "$2" > text 2>&1
        code=$?
        if [ $code -ne "$1" ]; then
            echo "DIFFERS $2: ${which##*/}: exit code $code, not $1: $(head -n 1 text)"
            differ=$((differ + 1))
        fi
    done
}
for file in right.chi ./right.chi "$temp/right.chi" link_to_right.chi; do expect 0 "$file"; done
expect 1 imports_link_to_right.chi
for file in right.txt .chi chi ./.chi folder.chi folder.chi/inside folder.chi/.chi folder.chi/ pipe.chi link_to_pipe.chi link_to_right \
    gone.chi /dev/null "" imports_pipe.chi imports_link_to_pipe.chi imports_folder.chi; do
    expect 2 "$file"
done
expect 1 imports_gone.chi

# What cannot be read goes before every error in a file after it and after every error in a file before it (23.3).
printf "$right" > fine.chi
printf 'pub fn f() {\n    x = 1\n}\n' > wrong_name.chi
printf 'fn\n' > wrong_syntax.chi
printf 'import pipe\nlet x = $\n' > wrong_byte.chi
printf "import gone\n$right" > wants_gone.chi
printf "import pipe\n$right" > wants_pipe.chi
printf "$right" > closed.chi
chmod 000 closed.chi
{ printf 'import pipe\n'; awk 'BEGIN { for (i = 0; i < 41944; i++) printf "//%97s\n", "" }'; } > too_large.chi
# first <exit code> <what is reported: a part of the message of both> <line of the main module>...
number=0
first() {
    code=$1
    part=$2
    shift 2
    number=$((number + 1))
    { printf '%s\n' "$@"; printf "$right"; } > "first_$number.chi"
    expect "$code" "first_$number.chi"
    # There is no output for a file that cannot be read.
    perl -e 'alarm 20; exec @ARGV' "$compile" --check "first_$number.chi" > lines 2> text
    if [ "$code" -eq 1 ]; then
        "$chidoli" check "first_$number.chi" 2>&1 | MAIN=first_$number.chi awk -f "$places" > want
        cmp -s lines want || { echo "DIFFERS first_$number.chi: $(head -n 1 want), not $(head -n 1 lines)"; differ=$((differ + 1)); }
        mv lines text
    elif [ -s lines ]; then
        echo "DIFFERS first_$number.chi: output for a file that cannot be read"
        differ=$((differ + 1))
    fi
    grep -q -F "$part" text || { echo "DIFFERS first_$number.chi: no $part: $(head -n 1 text)"; differ=$((differ + 1)); }
}
for bad in pipe folder closed; do
    first 2 $bad.chi "import $bad"
    first 2 $bad.chi "import fine" "import $bad"
    first 2 $bad.chi "import $bad" "import wrong_syntax"
    first 2 $bad.chi "import wrong_name" "import $bad"
    first 2 $bad.chi "import gone" "import $bad" "let y = x"
    first 1 "wrong_syntax.chi" "import wrong_syntax" "import $bad"
    first 1 "error E2" "import $bad" "fn"
    first 1 "error E1" "import $bad" 'let y = $'
    first 1 "error E2" "import $bad" "import fine fine"
done
first 1 wrong_byte.chi "import wrong_byte"
first 1 wrong_syntax.chi "import wants_pipe" "import wrong_syntax"
first 2 pipe.chi "import wants_pipe" "import wants_gone"
first 2 folder.chi "import wants_pipe" "import folder" "import wrong_syntax"
first 1 too_large.chi "import too_large" "import folder2"
first 1 too_large.chi "import too_large"
chmod 600 closed.chi
echo "usage: differ $differ"
[ $differ -eq 0 ]
