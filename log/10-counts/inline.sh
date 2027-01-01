#!/bin/sh
# Which `let` are forced by a rule? Puts each one of single.awk into its only use, one at a time, and asks the
# official compiler. inline.sh <folder> <main file> <output> [--c-header]; for src/ with --c-header
# A line of the output: file, line of the let, line of its use, name, "mut" if its value has a `mut`, the codes or "ok".
set -u
cd "$(dirname "$0")/../.."
LC_ALL=C; export LC_ALL
from=$1; main=$2; out=$3; how=${4-}
w=$(mktemp -d); cp "$from"/*.chi "$w"/; : > "$out"
for f in "$from"/*.chi; do
  b=$(basename "$f")
  awk -f log/10-counts/single.awk "$f" | while read -r a u name; do
    awk -v a="$a" -v u="$u" -v name="$name" '
      NR == a { value = $0; sub(/^ +let [a-z_0-9]+ = /, "", value); sub(/ *\/\/.*/, "", value)
        d = 0; wide = 0; s = value; gsub(/"[^"]*"/, "\"\"", s)
        for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c ~ /[([{]/) d++; else if (c ~ /[])}]/) d--; else if (c == " " && d == 0) wide = 1 }
        if (wide) value = "(" value ")"; next }
      NR == u { line = $0; done = ""
        while (match(line, name)) {
          p = substr(line, 1, RSTART - 1); l = substr(p, length(p), 1); r = substr(line, RSTART + RLENGTH, 1)
          if ((l !~ /[a-z_0-9.]/ || p ~ /[.][.]$/) && r !~ /[a-z_0-9:]/) { done = done p value; line = substr(line, RSTART + RLENGTH); break }
          done = done p name; line = substr(line, RSTART + RLENGTH) }
        print done line; next }
      { print }' "$f" > "$w/$b"
    top=$main; case $b in layout.chi|format_main.chi) top=format_main.chi ;; parse_main.chi|lex_main.chi) top=$b ;; esac
    codes=$(.tools/chidoli check $how "$w/$top" 2>&1 >/dev/null | grep -oE 'error\[?:? ?\[?E[0-9]{4}|E[0-9]{4}' | grep -oE 'E[0-9]{4}' | sort | uniq | tr '\n' ' ')
    has=no; sed -n "${a}p" "$f" | grep -q 'mut ' && has=mut
    echo "$b $a $u $name $has ${codes:-ok}" >> "$out"
    cp "$f" "$w/$b"
  done
done
rm -rf "$w"
