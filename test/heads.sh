#!/bin/sh
# heads.sh <folder>: makes programs of several modules for the question where the head of a file ends, its imports,
# and what an error there or after it means for the files that it imports. The first pass over a file reads only its
# head (docs/compiler.md). test/compile_edge.sh compares them.
set -u
folder=$1
LC_ALL=C
export LC_ALL
long=$(awk 'BEGIN { for (i = 0; i < 255; i++) printf "n" }')
main='fn main() {\n}\n'

# program <name> <main module> [<module a>]: the texts are formats of printf.
program() {
    mkdir "$folder/$1" || exit 1
    # shellcheck disable=SC2059
    printf "$2" > "$folder/$1/main.chi"
    # shellcheck disable=SC2059
    [ $# -eq 2 ] || printf "$3" > "$folder/$1/a.chi"
}

# One line that is the last one of a head, or the first one after it, or an error in it. It stands at the start of
# the main module, after imports, and before imports. The module `a` is right, or has an error too.
number=0
while IFS= read -r line; do
    number=$((number + 1))
    for other in right wrong; do
        a='pub fn f() {\n}\n'
        [ $other = right ] || a='import b\nfn\n'
        program "head_first_${number}_$other" "$line\n$main" "$a"
        program "head_after_${number}_$other" "// c\nimport a\n\n\timport b // import c\n$line\n$main" "$a"
        program "head_before_${number}_$other" "$line\nimport a\n$main" "$a"
    done
    # In the other file, whose imports are missing.
    program "head_inside_$number" "import a\n$main" "import b\n$line\nimport c\nfn g() {\n}\n"
done << END

import a
import a b
import
import\na
import // c\na
import fn
import a;
import a.f
import a import b
import a, b
import_a
importa
import/a
import//a
import "a"
import 1a
import _a
import A
import i64
import main
import \$
import a \$
import a // \$
import a /* c */
import\ta
import a\r
import a\rimport b
\rimport a
\001import a
import a\001
\$
// \303\251
// \001
/
/ / c
;import a
"import a
'
pub import a
@noalloc import a
Import a
let
let x = 1
let x = \$
fn
.a
import $long
import n$long
import n$long b
END

# The end of the file instead of the end of a line.
number=0
while IFS= read -r line; do
    number=$((number + 1))
    program "head_ends_$number" "$line"
    program "head_ends_after_$number" "import a\n$line" 'pub fn f() {\n}\n'
    program "head_ends_inside_$number" "import a\n$main" "$line"
done << END


i
impor
import
import a
import b
import b //
import b // c
import b /
import b\r
//
/
 \t
\n
// c\n\n
END

# One module too many, and another error before or after it. Missing files count too.
number=0
imports() {
    awk -v from="$1" -v to="$2" 'BEGIN { for (i = from; i <= to; i++) printf "import m%d\\n", i }'
}
for count in 1023 1024; do
    for line in '' 'import o' 'import o b' 'import o\n$' 'import o\nfn' 'fn\nimport o' '$\nimport o' 'import A\nimport o' 'import o\nimport p b' \
        'import m1\nimport o' 'import main\nimport o' 'import o\n/' 'import\nimport o'; do
        number=$((number + 1))
        program "head_modules_$number" "$(imports 2 $count)$line\n$main"
        program "head_modules_inside_$number" "import a\n$(imports 3 $count)$main" "$line\n"
        program "head_modules_later_$number" "import a\n$(imports 3 $count)$line\n$main" 'fn\n'
    done
done

# Large heads, and large files after a small one.
comments() {
    awk -v bytes="$1" 'BEGIN {
        for (; bytes >= 200; bytes -= 100) printf "// import %89s\n", ""
        printf "//%*s\n", bytes - 3, ""
    }'
}
# large <name> <end of the main module> <end of the module a>: together they have the most bytes, or more.
large() {
    mkdir "$folder/$1" || exit 1
    # shellcheck disable=SC2059
    { printf 'import a\n'; comments "$2"; printf "$3"; } > "$folder/$1/main.chi"
    # shellcheck disable=SC2059
    { comments "$4"; printf "$5"; } > "$folder/$1/a.chi"
}
# The ends have 25 and 29 bytes, and `import a` has 9.
large long_head_of_comments 4000000 "import b\n${main}  " 194241 'pub fn f() {\n}\n//34567890123\n'
large long_import 1000 "import b\n${main}  " 4193241 'pub fn f() {\n}\n//34567890123\n'
for folder_of in long_head_of_comments long_import; do printf '' > "$folder/$folder_of/b.chi"; done
large head_large_one_over 4000000 "import b\n${main}  " 194242 'pub fn f() {\n}\n//34567890123\n'
large head_large_wrong 4000000 "import b \$\n$main" 1000 'fn\n'
large head_large_wrong_after 4000000 "import b\n$main\$\n" 1000 'fn\n'
large head_large_wrong_import 1000 "$main" 4100000 'import b\nfn\n'
large head_large_over 1000 "$main" 4194000 'import b\nfn\n'
large head_large_over_first 4194290 "$main" 1000 'fn\n'
large head_large_over_after_error 1000 "$main\$\n" 4194000 'fn\n'
