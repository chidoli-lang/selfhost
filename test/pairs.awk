# pairs.awk <file> <file>
#
# For the scripts that make grids for test/compile_edge.sh: writes each pair of a line of the first file and one of the
# second as $TEMPLATE gives it, with @A and @B in the places of the two. The first line can have the place of the second one
# in it. @N is the number of the first line. The template is no variable of awk, whose -v would make the end of a line of `\n`.
#
# @C and @P stand for the second line too, but the pair is left out if that is no call, or no place: where the grammar wants one,
# all else is an error that hides those of the other functions in the program.
function put(text, name, by,    at, out) {
    # No `sub`, because an `&` in the new text has a meaning there.
    out = ""
    while ((at = index(text, name)) > 0) {
        out = out substr(text, 1, at - 1) by
        text = substr(text, at + length(name))
    }
    return out text
}
# A name with parentheses after it, up to the end.
function is_call(text,    i, depth, c) {
    if (text !~ /^[a-z_0-9#]+\(.*\)$/) return 0
    for (i = 1; i < length(text); i++) {
        c = substr(text, i, 1)
        if (c == "(") depth++
        if (c == ")" && --depth == 0) return 0
    }
    return 1
}
function is_place(text) {
    return text ~ /^[a-z][A-Za-z_0-9]*([.][a-z]+|\[[a-z0-9]+\])*$/
}
BEGIN { template = ENVIRON["TEMPLATE"] }
NR == FNR { first[++count] = $0; next }
{
    call = is_call($0)
    place = is_place($0)
    for (i = 1; i <= count; i++) {
        made = put(put(template, "@N", i), "@A", first[i])
        if (index(made, "@C") > 0 && !call || index(made, "@P") > 0 && !place) continue
        print put(put(put(made, "@B", $0), "@C", $0), "@P", $0)
    }
}
