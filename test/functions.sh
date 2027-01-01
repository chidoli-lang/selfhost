#!/bin/sh
# functions.sh <folder> <name> <number in one program> <file with what stands before them> [<modules> [<file>]]
#
# For the scripts that make grids for test/compile_edge.sh: writes programs named grid_<name>_*.chi. It reads
# one function in each line, with `\n` for the ends of its lines and `#` for its number. With <modules>, a folder
# with the other files of each program, the programs are folders, and the functions stand in <file>, otherwise in
# main.chi.
awk -v folder="$1" -v name="$2" -v most="$3" -v before="$4" -v modules="${5:-}" -v into="${6:-main.chi}" \
    "$(cat test/fresh.awk)"'
    BEGIN { while ((getline line < before) > 0) head = head line "\n" }
    {
        if (count % most == 0) {
            if (file != "") close(file)
            file = folder "/grid_" name "_" count / most
            if (modules == "") file = file ".chi"
            else {
                system("mkdir \"" file "\" && cp \"" modules "\"/*.chi \"" file "\"")
                file = file "/" into
            }
            fresh(file, folder)
            printf "%s", head > file
            if (into == "main.chi") print "fn main() {}" > file
        }
        gsub(/#/, count % most)
        gsub(/\\n/, "\n")
        print > file
        count++
    }'
