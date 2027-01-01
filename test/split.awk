# Splits a program of one file into three modules: -v seed=<n> -v folder=<folder that is there>, the program as
# input. For test/changed.sh. Each top-level declaration goes to one of them by chance, but what it uses never stands
# above it: main.chi imports a.chi and b.chi, and a.chi imports b.chi. What is moved becomes `pub`, and its name
# gets the module before it where another one uses it. No local can have the name of a declaration (4.4), so only
# fields must be told apart, by what stands around the name.
function words(text, kind,  out, rest, word, before, after) {
    # kind "": notes what declaration `here` uses. Otherwise gives the text as module `kind` has to write it.
    out = ""; rest = text; before = ""
    while (match(rest, /"([^"\\]|\\.)*"|\/\/.*|[A-Za-z_0-9]+/)) {
        word = substr(rest, RSTART, RLENGTH)
        if (RSTART > 1) before = substr(rest, RSTART - 1, 1)
        after = substr(rest, RSTART + RLENGTH)
        out = out substr(rest, 1, RSTART - 1)
        if (word in row && before != "." && after !~ /^:/) {
            if (kind == "") uses[here, ++used[here]] = row[word]
            else if (level[row[word]] != kind) word = name[level[row[word]]] "." word
        }
        out = out word
        before = substr(word, length(word))
        rest = after
    }
    return out rest
}
BEGIN { srand(seed); name[1] = "b"; name[2] = "a"; name[3] = "main"; here = 0 }
# A mark goes with the declaration after it.
/^@noalloc/ { mark = $0 "\n"; next }
/^(fn|let|struct|union|type) [A-Za-z_]/ {
    here = ++count
    marks[here] = mark
    mark = ""
    text = $0
    sub(/^[a-z]+ /, "", text)
    match(text, /^[A-Za-z_0-9]+/)
    own[here] = substr(text, 1, RLENGTH)
    # The second declaration of a name stays with the first one.
    if (own[here] in row) same[here] = row[own[here]]; else row[own[here]] = here
    level[here] = own[here] == "main" ? 3 : int(rand() * 3) + 1
}
# What stands before the first declaration is the header of the test.
here > 0 { line[here, ++lines[here]] = $0 }
END {
    for (here = 1; here <= count; here++) for (i = 1; i <= lines[here]; i++) words(line[here, i], "")
    do {
        again = 0
        for (i = 1; i <= count; i++) {
            if ((i in same) && level[i] != level[same[i]]) { level[i] = level[same[i]]; again = 1 }
            for (k = 1; k <= used[i]; k++) if (level[uses[i, k]] > level[i]) { level[uses[i, k]] = level[i]; again = 1 }
        }
    } while (again && ++rounds < 1000)
    print "import a\nimport b" > (folder "/main.chi")
    print "import b" > (folder "/a.chi")
    printf "" > (folder "/b.chi")
    for (i = 1; i <= count; i++) {
        file = folder "/" name[level[i]] ".chi"
        for (k = 1; k <= lines[i]; k++) {
            text = words(line[i, k], level[i])
            print (k == 1 ? marks[i] : "") (k == 1 && level[i] < 3 ? "pub " : "") text > file
        }
    }
}
