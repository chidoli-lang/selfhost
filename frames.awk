# Compares the frames that the C compiler reports with the costs in the C (11.8). Input: the C that out/compile wrote,
# then the file of -fstack-usage for it. `inside=1` says that the functions marked CHD_INSIDE are parts of others.
# Output, a line for each function of the program with a frame:
#
#   frame <sum of its reports> <4 x cost> <name>
#
# then `fails <name>` for each whose sum is larger or not known, or that has no report, and `wrong <what>` for a frame of
# anything else that is too large, without a limit, or of a function that is not known.
FILENAME == ARGV[1] {
    if (/\/\* cost [0-9]+ \*\/$/) {
        match($0, /chd[gu]_[A-Za-z0-9_]+\(/)
        name = substr($0, RSTART, RLENGTH - 1)
        cost[name] = $(NF - 1)
        if (!inside || $1 != "CHD_INSIDE") wanted[name] = 1
    } else if (match($0, /^int32_t chd_[a-z]+(_[0-9]+)?\(.* CHD_SYMBOL\("/)) {
        # The C compiler can report a function that C calls with its name for C.
        symbol = substr($0, RLENGTH + 1)
        sub(/".*/, "", symbol)
        name = $2
        sub(/\(.*/, "", name)
        called[symbol] = name
    }
    next
}
{
    split($0, field, "\t")
    name = field[1]
    sub(/^.*:/, "", name)
    sub(/[ (].*$/, "", name)
    # A copy or a piece that the C compiler made has more after a point.
    whole = name !~ /\./
    sub(/\..*$/, "", name)
    # Clang puts a byte 1 before a name that the C gives with `__asm__`.
    sub(/^\001/, "", name)
    plain = name
    sub(/^_/, "", plain)
    if (plain ~ /^chd[gu]?_/ || (plain in called)) name = plain
    if (name in called) name = called[name]
    bounded = field[3] ~ /^(static|dynamic,bounded)$/
    if (name ~ /^chd[gu]_/) {
        if (!bounded || !(name in cost)) bad[name] = 1
        if (whole) delete wanted[name]
        sum[name] += field[2] + 16
        next
    }
    if (!bounded || (name !~ /^chd_/ && name != "main")) print "wrong " $0
    # What is there only for one exported function counts together, and so does what is there only for the start (35.10).
    group = "runtime"
    if (match(name, /^chd_(export|body)_[0-9]+$/)) {
        sub(/^chd_(export|body)_/, "", name)
        group = "export " name
    } else if (name ~ /^chd_start(_with)?$/) {
        group = "start"
    } else if (name == "chd_constants") {
        group = "constants"
    }
    other[group] += field[2] + 16
}
END {
    for (name in wanted) if (!(name in sum)) { sum[name] = 0; bad[name] = 1 }
    for (name in sum) {
        print "frame", sum[name], 4 * cost[name], name
        if (name in bad || name in wanted || sum[name] > 4 * cost[name]) print "fails", name
    }
    # The constants are computed in the first start, when nothing else runs yet. 32 KiB are for the runtime with the C
    # library, which needs 16 of them: so all functions of the runtime together may have the rest.
    for (group in other) {
        most = 16384
        if (group == "constants") { most = 49152; other[group] += other["start"] }
        if (other[group] > most) print "wrong", group, other[group], most
    }
}
