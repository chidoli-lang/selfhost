# Compares the frames that the C compiler reports with the costs in the C (11.8). Input: the C that out/compile wrote,
# then the file of -fstack-usage for it. Output, a line for each function of the program with a frame:
#
#   frame <sum of its reports> <4 x cost> <name>
#
# then `fails <name>` for each whose sum is larger or not known, and `wrong <report>` for a frame of anything else
# without a limit. A function without a report is not in the program: nothing calls it, or it is a part of others.
FILENAME == ARGV[1] {
    if (/\/\* cost [0-9]+ \*\/$/) {
        match($0, /chdu_[A-Za-z0-9_]+\(/)
        cost[substr($0, RSTART, RLENGTH - 1)] = $(NF - 1)
    }
    next
}
{
    split($0, field, "\t")
    name = field[1]
    sub(/^.*:/, "", name)
    sub(/[ (].*$/, "", name)
    # A copy or a piece that the C compiler made has more after a point.
    sub(/\..*$/, "", name)
    sub(/^_chdu_/, "chdu_", name)
    bounded = field[3] ~ /^(static|dynamic,bounded)$/
    if (name !~ /^chdu_/) {
        # The functions that C calls have 16 KiB (35.10), the runtime too.
        if (!bounded || field[2] > 16384) print "wrong " $0
        next
    }
    if (!bounded || !(name in cost)) bad[name] = 1
    sum[name] += field[2] + 16
}
END {
    for (name in sum) {
        print "frame", sum[name], 4 * cost[name], name
        if (name in bad || sum[name] > 4 * cost[name]) print "fails", name
    }
}
