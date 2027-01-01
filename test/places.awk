# Keeps the places from messages of the official compiler, and of programs that stop, without the texts and the
# help: `error[E3001] folder/main.chi:3:4: text` as `error E3001 3 4`, and `more errors: 7` as `more 7`. For another
# file of the program, its name stands after the place. MAIN is the path of the main module.
BEGIN {
    main = ENVIRON["MAIN"]
    folder = main
    sub(/[^\/]*$/, "", folder)
}
/^more errors: / { print "more", $3; next }
/^[a-z]+\[[ER][0-9]+\] / {
    open = index($0, "[")
    shut = index($0, "]")
    rest = substr($0, shut + 2)
    if (index(rest, folder) != 1) next
    rest = substr(rest, length(folder) + 1)
    # A path may have a colon in it, the name of a module not.
    file = ""
    if (index(folder rest, main ":") == 1) rest = substr(rest, length(main) - length(folder) + 1)
    else { file = " " substr(rest, 1, index(rest, ":") - 1); rest = substr(rest, index(rest, ":")) }
    split(rest, place, ":")
    print substr($0, 1, open - 1), substr($0, open + 1, shut - open - 1), place[2], place[3] file
}
