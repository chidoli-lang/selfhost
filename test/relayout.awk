# Writes files whose layout is changed at random, for test/format_edge.sh:
#   awk -v files=<number> -v seed=<seed> -v prefix=<path> -v sources=<list> -f test/relayout.awk
# The list has names of files without errors. The tokens stay as they are but for
# final commas; blanks, line breaks and comments are made anew. With `-v plain=1`,
# one file from the first source: nothing is random, and every list has breaks.
#
# A line break is made only where 2.12 inserts no terminator, or where the source
# has one. In a list (3.11, case 3) there are breaks either nowhere or everywhere,
# with a final comma. So nearly all of the files are accepted.

function pick(n) { return 1 + int(rand() * n) }
function chance(p) { return !plain && rand() < p }

# Reads a file and what the lexer and the parser say about it.
function load(file,    line, text, command, part, k, depth, open, node, begin) {
    text = ""
    while ((getline line < file) > 0) text = text line "\n"
    close(file)
    count = 0
    split("", ended); split("", list); split("", body); split("", mate); split("", at_start); split("", at_end)
    command = "out/lex " file " 2>&1"
    while ((command | getline line) > 0) {
        split(line, part, " ")
        if (part[1] == "error") { count = 0; break }
        if (part[3] == "comment") continue
        if (part[3] == "line") { ended[count] = 1; continue }
        count++
        token[count] = substr(text, part[1] + 1, part[2])
        kind[count] = part[3]
        at_start[part[1]] = count
        at_end[part[1] + part[2]] = count
    }
    close(command)
    if (count < 2) return 0
    depth = 0
    for (k = 1; k <= count; k++) {
        if (kind[k] != "op") continue
        if (token[k] ~ /^[(\[{]$/) stack[++depth] = k
        else if (token[k] ~ /^[)\]}]$/) { open = stack[depth--]; mate[open] = k; mate[k] = open }
    }
    command = "out/parse " file " 2>&1"
    while ((command | getline line) > 0) {
        split(line, part, " ")
        if (part[1] == "error") { count = 0; break }
        node = part[4]; begin = at_start[part[2]]; k = at_end[part[3]]
        if (node == "call" || node == "value" || node == "array" || node == "struct_lit") {
            if (kind[k] == "op" && k in mate) list[mate[k]] = 1
        } else if (node == "fn" || node == "extern" || node == "export") {
            for (k = begin; token[k] != "(" || kind[k] != "op"; k++) ;
            list[k] = 1
        }
    }
    close(command)
    for (k = 1; k <= count; k++) if (token[k] == "{" && kind[k] == "op" && !(k in list)) body[k] = 1
    return count > 1
}

# Zero or more blanks.
function blanks(most,    n, text) {
    text = ""
    if (plain) return " "
    for (n = int(rand() * (most + 1)); n > 0; n--) text = text (chance(0.15) ? "\t" : " ")
    return text
}
function ending() { return crlf == 2 || crlf == 1 && chance(0.5) ? "\r\n" : "\n" }

# The end of a line, further lines without code, and the start of the next one.
function lines(    text) {
    text = ""
    if (chance(remarks)) text = blanks(3) comment[pick(comments)]
    else if (chance(0.2)) text = blanks(2)
    text = text ending()
    while (chance(empties)) {
        if (chance(remarks)) text = text blanks(9) comment[pick(comments)] ending()
        else text = text (chance(0.2) ? blanks(5) : "") ending()
    }
    return text blanks(12)
}

# What is between two tokens on one line. Without a blank, they must stay two.
function gap(i,    a, b) {
    a = substr(token[i], length(token[i])); b = substr(token[i + 1], 1, 1)
    if (chance(0.5)) return " "
    if (a ~ /[A-Za-z0-9_"'c]/ && b ~ /[A-Za-z0-9_"'c]/) return " " blanks(3)
    if ((kind[i] == "int" || kind[i] == "float") && b == ".") return token[i + 1] == ".." ? blanks(2) : " " blanks(2)
    if (kind[i] == "op" && kind[i + 1] == "op" && index("+-*/%&|^<>=?.:~", a) && index("+-*/%&|^<>=?.", b)) return " " blanks(2)
    return blanks(2)
}

# Whether the line may end between the tokens i and i + 1 where the source has no
# terminator.
function breakable(i) {
    if (kind[i] == "name" || kind[i] == "int" || kind[i] == "float" || kind[i] == "string" || kind[i] == "byte" || kind[i] == "mark") return 0
    if (kind[i] == "op") return token[i] !~ /^[)\]}?]$/
    return token[i] !~ /^(true|false|break|continue|return|else|import|export)$/ && !((i + 1) in body)
}

function write(name,    i, k, depth, inline, text, separator, last) {
    text = ""
    if (chance(0.3)) text = chance(0.5) ? lines() : blanks(4)
    depth = 0; inline = 0
    for (i = 1; i <= count; i++) {
        text = text token[i]
        if (i == count) break
        if (kind[i] == "op" && token[i] ~ /^[(\[{]$/) {
            depth++
            # 0: breaks where they may be, 1: a list with them, 2: one without.
            mode[depth] = 0
            if (i in list && mate[i] > i + 1) mode[depth] = inline || !plain && !chance(wide) ? 2 : 1
            if (mode[depth] == 2) inline++
        }
        separator = ""
        if ((i in ended) || (i in body) && mate[i] > i + 1) {
            separator = lines()
        } else if ((i in body)) {
            separator = chance(0.4) ? lines() : blanks(3)
        } else if (!inline && breakable(i) && !((i in list) && mate[i] == i + 1) && chance(breaks)) {
            separator = lines()
        } else {
            separator = gap(i)
        }
        if (kind[i + 1] == "op" && token[i + 1] ~ /^[)\]}]$/) {
            if (mode[depth] == 2) {
                inline--
                if (token[i] == ",") {
                    if (chance(0.5)) text = substr(text, 1, length(text) - 1)
                } else if (chance(0.3)) text = text blanks(1) ","
            } else if (mode[depth] == 1) {
                if (token[i] != ",") text = text blanks(1) (chance(0.01) ? lines() : "") ","
                separator = lines()
            }
            depth--
        }
        text = text separator
    }
    if (chance(0.3)) text = text blanks(2) comment[pick(comments)]
    if (chance(0.8)) text = text ending()
    while (chance(empties)) text = text (chance(0.4) ? blanks(4) comment[pick(comments)] : "") ending()
    printf "%s", text > name
    close(name)
}

BEGIN {
    srand(seed)
    comments = split("//|//x|// x|//  x  |// \t|//\tx\t|//x\t |///|//    |// \303\251 {|//(|//}|//,|// fn main() {|//\"|//x\303\251   ", comment, "|")
    while ((getline line < sources) > 0) source[++total] = line
    if (plain) {
        load(source[1])
        wide = 1
        write(prefix ".chi")
        exit
    }
    for (n = 0; n < files; ) {
        # The first source has all forms, so it is taken often.
        if (!load(source[chance(0.15) ? 1 : pick(total)])) continue
        for (times = pick(3); times > 0 && n < files; times--) {
            crlf = pick(5) - 3
            remarks = chance(0.3) ? 0 : rand() * 0.5
            empties = chance(0.2) ? 0 : rand() * 0.6
            breaks = chance(0.2) ? 0 : rand() * 0.5
            wide = rand()
            write(prefix n ".chi")
            n++
        }
    }
}
