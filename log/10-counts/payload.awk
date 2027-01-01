# Names of payloads in patterns that their block does not read.
function done(  i, j, d, n, name) {
  for (i = 1; i <= rows; i++) if (match(t[i], /\([a-z_0-9]+\) \{\}?$/) && (t[i] ~ /^ *[A-Za-z.]+\([a-z_0-9]+\) \{\}?$/ || t[i] ~ / is [A-Za-z.]+\([a-z_0-9]+\) \{\}?$/)) {
    name = substr(t[i], RSTART + 1); sub(/\).*/, "", name); all++
    n = 0; if (t[i] !~ /\{\}$/) { d = 1; for (j = i + 1; j <= rows && d > 0; j++) { if (t[j] ~ /^ *\}/) d--; if (d > 0 && t[j] ~ "(^|[^a-z_0-9.]|[.][.])" name "([^a-z_0-9]|$)") n++; if (t[j] ~ /\{$/) d++ } }
    if (!n) { unread++; print file ":" i ": " t[i] } } rows = 0 }
FNR == 1 && NR > 1 { done() } { file = FILENAME } { sub(/ *\/\/.*/, ""); t[++rows] = $0 } END { done(); print "payload names " all ", unread " unread }
