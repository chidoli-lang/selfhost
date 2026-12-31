# Checks one output of out/parse (docs/tree.md) with that of out/lex for the same
# file: the places of the nodes, and the number and kinds of their children. Each
# node begins and ends with a token, and each token is in a declaration. Use:
#   awk -v items=<output of out/lex> -f test/tree_items.awk <output>
# It prints the first problem and gives 1.
function wrong(what) {
    print "line " NR ": " what ": " $0
    failed = 1
    exit 1
}
# The children of a node are all known: `kinds_at` has them as " a b c".
function finish(level,    kind, kinds) {
    kind = kind_at[level]; kinds = kinds_at[level]
    if (!(kind in form)) wrong("unknown kind " kind)
    if (kinds !~ ("^" form[kind] "$")) wrong("children of " kind " that starts at " start_at[level] ":" kinds)
}
BEGIN {
    X = " (binary|unary|paren|field|index|try|call|value|struct_lit|array|name|int|float|string|byte|bool)"
    T = " (type|array_type|slice_type|soa_type)"
    S = "(" X "| move)"
    split("import start resource type_param pattern break continue name int float string byte bool", leaves, " ")
    for (i in leaves) form[leaves[i]] = ""
    form["fn"] = "( type_param)*( param)*(" T ")? block"
    form["export"] = "( param)*(" T ")? block"
    form["extern"] = "( param)*(" T ")?"
    form["struct"] = "( type_param)*( field)*"
    form["union"] = "( type_param)*( case)*"
    form["distinct"] = T
    form["const"] = "(" T ")?(" X ")?"
    form["param"] = T
    form["case"] = "(" T ")?"
    form["type"] = "(" T ")*"
    form["array_type"] = X T
    form["slice_type"] = T
    form["soa_type"] = " (array_type|slice_type)"
    form["block"] = "( (let|var|assign|if|for|arena|match|defer|drop|break|continue|return|call|try))*"
    form["let"] = form["var"] = "(" T ")?(" S ")?"
    form["assign"] = X X
    form["if"] = "(" X " block( (if|block))?|" S " pattern block)"
    form["for"] = "(" X "(" X ")?)? block"
    form["arena"] = X " block"
    form["match"] = S "( arm)*"
    form["arm"] = " pattern block"
    form["defer"] = " call"
    form["drop"] = " (call|try)"
    form["return"] = "(" S ")?"
    form["move"] = " name"
    form["mut"] = " (name|field|index)"
    form["binary"] = form["index"] = X X
    form["unary"] = form["paren"] = form["try"] = form["init"] = X
    form["call"] = "(" X "| move| mut)*"
    form["value"] = form["array"] = "(" X ")*"
    form["struct_lit"] = "( init)*"
    # A field of a struct has a type, one of an expression an operand.
    form["field"] = "(" T "|" X ")"
    tokens = covered = 0
    while ((getline line < items) > 0) {
        split(line, item, " ")
        if (item[3] == "line" || item[3] == "comment") continue
        token_at[tokens++] = item[1] + 0
        starts[item[1] + 0] = 1
        size = item[1] + item[2]
        ends[size] = 1
    }
    if (items == "") wrong("no output of the lexer")
    top = -1
    end_at[-1] = size + 0
    start_at[-1] = last_end[-1] = 0
}
{
    if ($1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || $3 !~ /^[0-9]+$/ || NF < 4) wrong("no node")
    depth = $1 + 0; start = $2 + 0; end = $3 + 0
    if (depth > top + 1) wrong("depth")
    while (top >= depth) { finish(top); top-- }
    if (start >= end) wrong("empty")
    if (!(start in starts) || !(end in ends)) wrong("not from a token to a token")
    if (start < start_at[depth - 1] || end > end_at[depth - 1]) wrong("outside of its parent")
    if (start < last_end[depth - 1]) wrong("overlaps the node before")
    last_end[depth - 1] = end
    if (depth == 0) {
        if (token_at[covered] != start) wrong("a token before is in no declaration")
        while (covered < tokens && token_at[covered] < end) covered++
        if ($4 !~ /^(import|start|fn|export|extern|struct|union|distinct|resource|const)$/) wrong("not a declaration")
    } else {
        # Of a long list only a part is kept: at most 3 of a run of one kind, and
        # in the kinds with any order, nothing after 400 characters.
        if ($4 == last_kind[depth - 1]) run_at[depth - 1]++
        else run_at[depth - 1] = 1
        last_kind[depth - 1] = $4
        if (run_at[depth - 1] <= 3 && (kind_at[depth - 1] !~ /^(block|call|value|array)$/ || length(kinds_at[depth - 1]) < 400)) kinds_at[depth - 1] = kinds_at[depth - 1] " " $4
    }
    top = depth
    kind_at[top] = $4; start_at[top] = start; end_at[top] = end
    kinds_at[top] = ""; last_kind[top] = ""; last_end[top] = start; run_at[top] = 0
}
END {
    if (failed) exit 1
    while (top >= 0) { finish(top); top-- }
    if (covered + 0 != tokens + 0) wrong("the last tokens are in no declaration")
}
