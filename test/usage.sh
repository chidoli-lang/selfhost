#!/bin/sh
# Checks that out/compile refuses what is no source file with exit code 2, as the official compiler does (12.2, 12.3,
# 23.2), and that it ends at all. Run it in the sandbox, after build.sh. COMPILE is another compiler to test.
set -u
cd "$(dirname "$0")/.." || exit 1
chidoli=$PWD/.tools/chidoli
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
echo "usage: differ $differ"
[ $differ -eq 0 ]
