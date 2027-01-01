# Changes one or two words of a program: -v seed=<n>, the program as input. The new words are from the program and
# from a list of those that section 37 is about. For test/changed.sh.
function pick(n) { return int(rand() * n) + 1 }
BEGIN {
    srand(seed)
    given = split("Ok None Some Err Ok(1) None Some(1) Err(1) zork i64 bool Result[i64] Result[bool] Result[i64,bool] Option[i64] ? drop is mut copy ref zeroed() true 1 1.5 \"a\" return if match let var ( ) _", word, " ")
    all = given
}
{ line[NR] = $0 }
END {
    for (i = 1; i <= NR; i++) {
        if (line[i] ~ /^ *\/\//) continue
        rest = line[i]; at = 1
        while (match(rest, /[A-Za-z_0-9]+|[^A-Za-z_0-9 ]/)) {
            count++
            row[count] = i; start[count] = at + RSTART - 1; size[count] = RLENGTH
            text = substr(rest, RSTART, RLENGTH)
            if (text ~ /^[A-Za-z]/) word[++all] = text
            at += RSTART + RLENGTH - 1
            rest = substr(rest, RSTART + RLENGTH)
        }
    }
    if (count == 0) exit
    k = pick(count)
    i = row[k]
    how = pick(10)
    # Mostly another word; sometimes one less, one more, or two that change places.
    old = substr(line[i], start[k], size[k])
    if (how <= 6) new = word[pick(rand() < 0.5 ? given : all)]
    else if (how == 7) new = ""
    else if (how == 8) new = old " " word[pick(given)]
    else if (how == 9) new = word[pick(given)] " " old
    else new = "copy(" old ")"
    line[i] = substr(line[i], 1, start[k] - 1) new substr(line[i], start[k] + size[k])
    for (i = 1; i <= NR; i++) print line[i]
}
