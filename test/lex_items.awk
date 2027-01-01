# Checks the output of lex for one accepted source, independently of the lexer:
# LC_ALL=C awk -v source=FILE -f lex_items.awk OUTPUT
# Items are in order and do not overlap, only blanks lie between them, the text of
# each fits its kind, and terminators stand where 2.12 asks for them.
# It reads the source line by line: no item goes over the end of a line.
function bad(what) {
    if (!failed) print "item " NR " (" $0 "): " what
    failed = 1
}

# Reads the next line, without its LF. `base` is its offset, `at` the place in it
# up to which everything is explained.
function advance() {
    if (asks) bad("no terminator before the end of the line")
    blank(length(text))
    base += length(text) + 1
    at = 0
    wait = 0
    if ((getline text < source) > 0) return 1
    text = ""
    ended = 1
    return 0
}

# Only blanks lie between `at` and `to`. A CR is one only at the end of a line.
function blank(to,    gap) {
    gap = substr(text, at + 1, to - at)
    if (to == length(text)) sub(/\r$/, "", gap)
    if (gap !~ /^[ \t]*$/) bad("something else before it: " gap)
}

BEGIN {
    asks = 0
    last = 0
    base = -1
    text = ""
    at = 0
    advance()
    number = "^([0-9][0-9_]*|0x[0-9a-fA-F_]+|0b[01_]+)$"
    float = "^[0-9][0-9_]*[.][0-9][0-9_]*([eE][-+]?[0-9][0-9_]*)?$"
    words = "^(fn|struct|let|var|if|else|for|in|break|continue|return|and|or|not|true|false|ref|mut|arena|match|type|distinct|defer|union|extern|soa|resource|move|import|pub|export|drop|is)$"
    never = "^(enum|module|while|loop|do|switch|case|null|nil|self|impl|trait|const|static)$"
    symbols = "^([-+*/%&|^~<>=(){},:.?]|[[]|[]]|<<|>>|==|!=|<=|>=|[-+*/%&|^]=|<<=|>>=|[.][.]|->)$"
}

{
    start = $1 + 0
    long = $2 + 0
    kind = $3
    if (kind == "line") {
        if (long != 0 || start != last) bad("wrong place")
        if (!asks) bad("no terminator is asked for")
        asks = 0
        wait = 1
        next
    }
    while (!ended && start > base + length(text)) advance()
    if (start < base + at) bad("overlaps")
    blank(start - base)
    item = substr(text, start - base + 1, long)
    if (length(item) != long) bad("goes over the end of the line")
    at = start - base + long
    if (kind == "comment") {
        rest = substr(text, at + 1)
        if (item !~ /^\/\// || item ~ /\r$/ || (rest != "" && rest != "\r")) bad("no comment")
        next
    }
    if (wait) bad("a terminator without the end of a line")
    if (long < 1) bad("empty")
    if (kind == "name") ok = item ~ /^[A-Za-z][A-Za-z0-9_]*$/ && item !~ words && item !~ never
    else if (kind == "word") ok = item ~ words
    else if (kind == "int") ok = item ~ number
    else if (kind == "float") ok = item ~ float
    else if (kind == "string") ok = item ~ /^".*"$/
    else if (kind == "byte") ok = item ~ /^'.*'$/
    else if (kind == "mark") ok = item == "@noalloc"
    else if (kind == "op") ok = item ~ symbols
    else ok = 0
    if (!ok) bad("the text does not fit: " item)
    asks = kind ~ /^(name|int|float|string|byte|mark)$/ || item ~ /^(true|false|break|continue|return|[)]|[]]|[}]|[?])$/
    last = start + long
}

END {
    if (asks) bad("no terminator at the end")
    while (!ended) advance()
    exit failed
}
