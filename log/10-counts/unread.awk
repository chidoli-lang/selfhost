# Names of `let` in functions that nothing reads: up to the next `let` with the same name.
function flush(  i, j, n) {
    for (i = 1; i <= lets; i++) {
        n = 0
        for (j = at[i] + 1; j <= rows; j++) {
            line = text[j]
            again = sub("^ +let " name[i] " = ", "", line)
            if (line ~ "(^|[^a-z_0-9.]|[.][.])" name[i] "([^a-z_0-9]|$)") n++
            if (again) break
        }
        if (n == 0) print FILENAME ":" where[i] ": " text[at[i]]
    }
    lets = rows = 0
}
/^(pub )?fn / { flush() }
{ text[++rows] = $0; sub(/\/\/.*/, "", text[rows]) }
/^ +let [a-z_0-9]+ = / { name[++lets] = $2; at[lets] = rows; where[lets] = FNR }
/^}/ { flush() }
