#!/bin/sh
# functions.sh <folder> <name> <number in one program> <file with what stands before them>
#
# For the scripts that make grids for test/compile_edge.sh: writes programs named grid_<name>_*.chi. It reads
# one function in each line, with `\n` for the ends of its lines and `#` for its number.
awk -v folder="$1" -v name="$2" -v most="$3" -v before="$4" "$(cat test/fresh.awk)"'
    BEGIN { while ((getline line < before) > 0) head = head line "\n" }
    {
        if (count % most == 0) {
            if (file != "") close(file)
            file = folder "/grid_" name "_" count / most ".chi"
            fresh(file, folder)
            printf "%sfn main() {}\n", head > file
        }
        gsub(/#/, count % most)
        gsub(/\\n/, "\n")
        print > file
        count++
    }'
