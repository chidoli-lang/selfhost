# For the scripts that make programs for test/compile_edge.sh: a file that is there already would be replaced
# without a word. Its name goes to the file `twice`, and test/compile_edge.sh fails.
function fresh(file, folder,  line) {
    if ((getline line < file) >= 0) print file >> (folder "/twice")
    close(file)
}
