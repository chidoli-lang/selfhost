#!/bin/sh
# The numbers of ../10-judgement.md: counts.sh <commit>, or without one for the files as they are.
set -eu
cd "$(dirname "$0")/../.."
LC_ALL=C
export LC_ALL
src=src
if [ $# -gt 0 ]; then
    temp=$(mktemp -d)
    trap 'rm -rf "${temp:?}"' EXIT
    git archive "$1" src | tar -x -C "$temp"
    src=$temp/src
fi
# The code without comments.
code() { cat "$src"/*.chi | sed 's/ *\/\/.*//'; }
say() { printf '%7d  %s\n' "$2" "$1"; }
count() { say "$1" "$(code | grep -cE "$2" || true)"; }

say 'lines of Chidoli' "$(cat "$src"/*.chi | wc -l)"
say "blocks that only write one text" "$(code | awk 'p1 ~ /(^| )(if|else).* \{$/ && $0 ~ /^ *\}/ && p ~ /^ +([a-z_]+\.)?(write_text|line)\("/ {n++} {p1 = p; p = $0} END {print n + 0}')"
say 'lines of C' "$(cat "$src"/*.c | wc -l)"
say 'functions' "$(code | grep -cE '^(pub |export .* )?fn ')"
echo 'Section 37'
say 'let that nobody reads' "$(for f in "$src"/*.chi; do awk -f log/10-counts/unread.awk "$f"; done | wc -l)"
count 'drop' '^ *drop '
count 'f(x)? alone' '^ +[a-z_.]+\(.*\)\?$'
count 'functions with Result[E]' '^(pub )?fn .*-> Result\[[A-Za-z.]*\]|^\) -> Result\[[A-Za-z.]*\]'
count 'is' ' is (Some|None)'
count 'match' '^ *match '
count 'empty arms' '^ *[A-Z][A-Za-z.]*(\(.*\))? \{\}$'
echo 'No row'
count 'lines with nothing' '(^|[^a-z_])nothing([^a-z_]|$)'
count 'if x == nothing {' '^ *(\} else )?if [^ ]+ == (parser\.)?nothing \{'
count 'loops' '^ *for .*nothing'
echo 'Parameters'
code | awk '
    /^(pub |export .* )?fn / { head = ""; open = 1 }
    open { head = head " " $0 }
    open && /\{$/ {
        open = 0
        sub(/^[^(]*fn [a-z_0-9]+(\[[^]]*\])?\(/, "", head); sub(/\) *(-> .*)?\{$/, "", head)
        n = gsub(/[a-z_0-9]+: /, "", head)
        all++; sum += n; if (n >= 8) many++; if (n > most) most = n
    }
    END { printf "%7d  functions with 8 or more, of %d; the most is %d, the mean %.1f\n%7d  parameters\n", many, all, most, sum / all, sum }'
count 'tokens: ref Pool[lexer.Token] in a head' 'tokens: ref (Pool\[(lexer\.)?Token\]|\[\](lexer\.)?Token|(lexer\.)?Tokens)'
count 'source: ref []u8 in a head' 'source: ref \[\]u8'
count 'used: mut i64 in a head' 'used: mut i64'
count 'mut used as an argument' 'mut used[,)]'
count 'mut facts as an argument' 'mut facts[,)]'
echo 'Numbers in place of unions, and of sizes'
count 'types that are distinct numbers' '^(pub )?type .* = distinct '
count 'constants of these types' '^(pub )?let [a-z_0-9]+: ([a-z]+\.)?[A-Z][A-Za-z]* = '
count 'unions' '^(pub )?union '
count 'sizes of a struct written as a number (+ 12 for a slot)' '[0-9]+ \+ 12\)'
count 'rows as parameters that are i32' '^    (node|row|token|declaration|value|part|parent|file|pattern|argument|call|target|at): i32,$|\((node|row|token|declaration|value|part|parent|file|pattern|argument|call|target|at): i32|, (node|row|token|declaration|value|part|parent|file|pattern|argument|call|target|at): i32'
echo 'Tables'
count 'alloc_pool' 'alloc_pool\('
count 'insert' '(^|[^a-z_.])insert\((mut )?[a-z]'
count 'append' '(^|[^a-z_.])append\((mut )?[a-z]'
count 'get, set, remove' '(^|[^a-z_.])(get|set|remove)\((mut )?[a-z]'
count 'alloc_list' 'alloc_list\('
count 'alloc_filled, alloc_zeroed' 'alloc_(filled|zeroed)\('
count 'fields that are pools' '^    [a-z_]+: Pool\['
count 'fields that are lists or slices' '^    [a-z_]+: (List\[|\[\])'
count 'fields that link rows by hand' '^    (next|child|parent|first|last|local|declaration): i32$'
count 'write_text' 'write_text\('
count 'literals of a struct with pools' ' = [a-z_.]*(Tokens|Tree|Names|Facts|Order|Sets|Paths|Calls)\{$'
