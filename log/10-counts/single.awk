# Each `let` on one line that is used once, with only comments and lets without `mut` between it and its use.
# Writes: line of the let, line of the use, name.
function flush(  i, j, k, n, at, ok, line) {
    for (i = 1; i <= rows; i++) {
        if (code[i] !~ /^ +let [a-z_0-9]+ = /) continue
        if (code[i] ~ /[{(,]$|[-+*\/%&|^=<>]$| (and|or)$/) continue
        line = code[i]; name = line; sub(/^ +let /, "", name); sub(/ = .*/, "", name)
        n = 0; at = 0
        for (j = i + 1; j <= rows; j++) {
            line = code[j]
            again = (line ~ "^ +let " name " = ")
            sub("^ +let " name " = ", "", line)
            gsub(/"[^"]*"/, "\"\"", line)
            k = gsub("(^|[^a-z_0-9.]|[.][.])" name "([^a-z_0-9:]|$)", "&", line)
            if (k) { n += k; if (!at) at = j }
            if (again) break
        }
        if (n != 1) continue
        ok = 1; open = 0
        for (j = i + 1; j < at; j++) {
            line = code[j]
            # a call over several lines may begin between them
            if (line ~ /^ *$/) continue
            if (line ~ /^ +let / && line !~ /mut /) continue
            if (line ~ /\($/ || open) { open = 1; if (line ~ /^ *\)/) { ok = 0 } continue }
            ok = 0
        }
        if (ok) print first + i - 1, first + at - 1, name
    }
    rows = 0
}
/^(pub |export .* )?fn / { flush(); first = FNR }
{ code[++rows] = $0; sub(/ *\/\/.*/, "", code[rows]); if (rows == 1) first = FNR }
/^}/ { flush() }
END { flush() }
