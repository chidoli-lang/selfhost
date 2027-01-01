#!/bin/sh
# Makes libraries and the C programs that call them for test/library.sh, in the folder that is given: every type of
# 35.2 at its limits, and the refusals of 35.7 for every kind of parameter.
set -eu
folder=$1
awk -v folder="$folder" '
    function chi(words) { gsub(/;/, "\n", words); gsub(/\^/, "    ", words); print words > library }
    function c(words) { gsub(/;;/, ";\n", words); print words > caller }
    function begin(name) {
        library = folder "/" name ".chi"
        caller = folder "/" name ".c"
        print "#include \"call.h\"" > caller
    }
    BEGIN {
        types = split("i8 i16 i32 i64 u8 u16 u32 u64 f32 f64", type, " ")
        split("int8_t int16_t int32_t int64_t uint8_t uint16_t uint32_t uint64_t float double", in_c, " ")
        split("INT8_MIN,-1,0,1,INT8_MAX INT16_MIN,-1,0,1,INT16_MAX INT32_MIN,-1,0,1,INT32_MAX INT64_MIN,-1,0,1,INT64_MAX 0,1,UINT8_MAX 0,1,UINT16_MAX 0,1,UINT32_MAX 0,1,UINT64_MAX 0,-0.0f,1.5f,-3.25e38f,1e-45f,1.0f/0.0f,0.0f/0.0f 0,-0.0,1.5,-1.7e308,5e-324,1.0/0.0,0.0/0.0", values, " ")
        for (i = 1; i <= types; i++) size[i] = substr(type[i], 2) / 8

        # Values that go in and come back, by themselves, behind an address and in slices, arrays and structs.
        begin("values")
        chi("export \"v_start\";")
        c("int main(void) {\n  void *work = memory(4096);;  SHOW(v_start(work, 4096, 1048576));;  bool b = false;;")
        for (i = 1; i <= types; i++) {
            t = type[i]; T = in_c[i]; U = toupper(t)
            one = i > 8 ? "1.0" : "1"
            chi("struct In" U " {;^before: u8;^value: " t ";^cells: [3]" t ";};")
            chi("export \"v_" t "_same\" fn same_" t "(x: " t ") -> " t " {;^return x;};")
            chi("export \"v_" t "_more\" fn more_" t "(x: " t ") -> " t " {;^return x + " one ";};")
            chi("export \"v_" t "_less\" fn less_" t "(x: " t ", y: bool) -> bool {;^return (x < " one ") == y;};")
            chi("export \"v_" t "_swap\" fn swap_" t "(a: mut " t ", b: ref " t ") -> " t " {;^let old = a;^a = b;^return old;};")
            chi("export \"v_" t "_slice\" fn slice_" t "(a: mut []" t ", b: ref []" t ") -> i64 {;^for i in 0..b.len {;^^a[i] = b[b.len - 1 - i];^};^return a.len;};")
            chi("export \"v_" t "_array\" fn array_" t "(a: mut [3]" t ", b: ref [2][3]" t ", c: mut [][2]" t ") {;^a[0] = b[1][2];^c[1][1] = b[0][1];^a[2] = c[0][1];};")
            chi("export \"v_" t "_struct\" fn struct_" t "(a: mut In" U ", b: ref []In" U ") -> " t " {;^a.cells[1] = b[1].value;^a.value = b[0].cells[2];^return b[1].cells[0];};")
            print "  {" > caller
            print "    " T " list[] = {" values[i] "}, out = 7, zero = 0;" > caller
            print "    enum { COUNT = sizeof list / sizeof list[0] };" > caller
            print "    for (int i = 0; i < COUNT; i++) {" > caller
            format = i > 8 ? "%.17g" : (i > 4 ? "%llu" : "%lld"); cast = i > 8 ? "(double)" : (i > 4 ? "(unsigned long long)" : "(long long)")
            show = "printf(\"" t " " format "\\n\", " cast "out);"
            print "      SHOW(v_" t "_same(list[i], &out));\n      " show > caller
            print "      SHOW(v_" t "_more(list[i], &out));\n      " show > caller
            print "      SHOW(v_" t "_less(list[i], i % 2, &b));\n      printf(\"%d\\n\", b);" > caller
            print "      SHOW(v_" t "_swap(&list[0], &list[i], &zero));\n      SHOW(v_" t "_swap(&list[0], &out, &zero));\n      " show > caller
            print "    }" > caller
            print "    " T " other[COUNT + 1], lines[2][3], pairs[2][2], row[3] = {0}; int64_t n = 0;" > caller
            print "    for (int i = 0; i < 6; i++) lines[i / 3][i % 3] = list[i % COUNT];\n    for (int i = 0; i < 4; i++) pairs[i / 2][i % 2] = list[(i + 1) % COUNT];\n    for (int i = 0; i <= COUNT; i++) other[i] = 3;" > caller
            print "    SHOW(v_" t "_slice(other, COUNT + 1, list, COUNT, &n));\n    SHOW(v_" t "_slice(other, COUNT - 1, list, COUNT, &n));\n    SHOW(v_" t "_slice(NULL, 0, NULL, 0, &n));\n    printf(\"%d\\n\", (int)n);" > caller
            print "    for (int i = 0; i <= COUNT; i++) { out = other[i]; " show " }" > caller
            print "    SHOW(v_" t "_array(&row, (const " T "(*)[2][3])&lines, pairs, 2));\n    SHOW(v_" t "_array(&row, (const " T "(*)[2][3])&lines, pairs, 1));" > caller
            print "    for (int i = 0; i < 3; i++) { out = row[i]; " show " }\n    out = pairs[1][1]; " show > caller
            print "    struct In" U " a = {1, 2, {3, 4, 5}}, both[2] = {{1, list[0], {list[0], list[1], list[2]}}, {2, list[1], {list[2], 0, 0}}};" > caller
            print "    SHOW(v_" t "_struct(&a, both, 2, &out)); " show " out = a.cells[1]; " show " out = a.value; " show > caller
            print "    SHOW(v_" t "_struct(&a, both, 1, &out)); " show " out = a.value; " show > caller
            print "  }" > caller
        }
        print "  free(work);\n  return 0;\n}" > caller
        close(library); close(caller)

        # Every kind of parameter at the edges of each check.
        begin("refused")
        chi("struct Pair {;^a: u8;^b: u32;};struct World {;^p: Pool[i64];^n: i64;};type D = distinct u16;export \"r_start\";")
        chi("export \"r_open\" fn open(a: mut Arena) -> World {;^return World{p: alloc_pool(mut a, 0), n: 1};};")
        kinds = split("one:i64:8:8 array:[3]u16:6:2 pair:Pair:8:4 name:D:2:2 bytes:[]u8:1:1 words:[]i32:4:4 pairs:[]Pair:8:4 rows:[][2]f64:16:8 text:str:1:1 world:World:0:16", kind, " ")
        for (i = 1; i <= kinds; i++) {
            split(kind[i], part, ":")
            for (m = 0; m < 2; m++) {
                if (m == 1 && part[1] == "text") continue
                mode = m ? "mut" : "ref"
                name = mode "_" part[1]
                # Two of them, for what overlaps, and a result.
                chi("export \"r_" name "\" fn " name "(a: " mode " " part[2] ", b: ref " part[2] ", c: mut u8) -> u16 {;^return 5;};")
            }
        }
        chi("export \"r_byte\" fn byte(a: mut []u8, b: mut []u8, c: ref []u8, d: ref []u8) {;};")
        print "int main(void) {\n  // The largest slice from `m` lies in this block, so it meets nothing else, wherever the block is.\n  char *m = malloc(1073741824 + 4096), *work = memory(64);\n  if (m == NULL) return 9;\n  memset(m, 0xAB, 4096);\n  uintptr_t high = UINTPTR_MAX - 63;" > caller
        print "  _Alignas(8) uint16_t out[4] = {1};\n  _Alignas(8) uint8_t c[8] = {1};\n  struct World *w = NULL, *v = NULL;" > caller
        print "  SHOW(r_byte(NULL, -1, NULL, 0, NULL, 0, NULL, 0));\n  SHOW(r_start(work, 64, 1048576));\n  SHOW(r_open(m + 1024, 96, &w));\n  SHOW(r_open(m + 1152, 96, &v));\n  if (w == NULL || v == NULL) return 9;" > caller
        for (i = 1; i <= kinds; i++) {
            split(kind[i], part, ":")
            n = part[3]; align = part[4]
            several = part[2] ~ /^\[\]/ || part[2] == "str"
            for (m = 0; m < 2; m++) {
                if (m == 1 && part[1] == "text") continue
                name = "r_" (m ? "mut" : "ref") "_" part[1]
                places = 0
                if (several) {
                    places = split("m,1 m,0 NULL,0 NULL,1 m,-1 m,INT64_MIN m,INT64_MAX m,1073741824/N m,1073741824/N+1 m+1,1 m+A/2,1 m+A/2,0 high,0 high,64/N high,64/N-1 m+1024,1 work,1 work,0 work+16,0 work+64-N,1 work+64,1 (char*)c,1 (char*)out,1 (char*)out,0", place, " ")
                } else if (part[1] == "world") {
                    places = split("w v NULL m+1032 m+1025 high+16 m m+1040 work (char*)v+96 (char*)v+88 (char*)v-16", place, " ")
                } else {
                    places = split("m NULL m+1 m+A/2 high high+64-N high+64-N-A m+1024 m+1024-N work work+64 work+64-N work-N m+256-N", place, " ")
                }
                good = several ? "(void *)(m + 256), 1" : (part[1] == "world" ? "v" : "(void *)(m + 256)")
                for (p = 1; p <= places; p++) {
                    text = place[p]
                    gsub(/N/, n, text); gsub("U" n "LL", "NULL", text); gsub(n "ULL", "NULL", text); gsub("I" n "T", "INT", text); gsub("M" "I" n, "MIN", text)
                    gsub(/A/, align, text); gsub("M" align "X", "MAX", text)
                    # A text that is accepted is read.
                    if (part[1] == "text" && text ~ /^(high.*(-1|,0)|work[+]64,1|m,1073741824.1)$/) continue
                    length_of = ""
                    if (several) { length_of = ", " substr(text, index(text, ",") + 1); text = substr(text, 1, index(text, ",") - 1) }
                    print "  SHOW(" name "((void *)(" text ")" length_of ", " good ", c, out));" > caller
                    print "  SHOW(" name "(" good ", (void *)(" text ")" length_of ", c, out));" > caller
                }
                # The last byte of the largest slice, and the one after it.
                if (several && part[1] != "text") for (p = 1; p >= 0; p--) {
                    print "  SHOW(" name "((void *)m, 1073741824/" n ", NULL, 0, (uint8_t *)m + 1073741824 - " p ", out));" > caller
                }
                # The places of the other two.
                split("c NULL work (uint8_t*)m (uint8_t*)(m+255) (uint8_t*)(m+256) (uint8_t*)out (uint8_t*)high (uint8_t*)UINTPTR_MAX (uint8_t*)(m+1024)", third, " ")
                first = several ? "(void *)m, 1" : (part[1] == "world" ? "w" : "(void *)m")
                for (p = 1; p <= 10; p++) {
                    if (third[p] !~ /UINTPTR/) print "  SHOW(" name "(" first ", " good ", (void *)(" third[p] "), out));" > caller
                    print "  SHOW(" name "(" first ", " good ", (void *)(" third[p] "), NULL));" > caller
                    # An address that is accepted is written to.
                    if (p != 8) print "  SHOW(" name "(" first ", " good ", c, (void *)(" third[p] ")));" > caller
                }
            }
        }
        # By one byte and by none, in each order, and two that are only read.
        for (i = 0; i <= 8; i++) print "  SHOW(r_byte((uint8_t *)m + 4, 4, (uint8_t *)m + " i ", 4, NULL, 0, NULL, 0));\n  SHOW(r_byte((uint8_t *)m + 4, 4, NULL, 0, (uint8_t *)m + " i ", 4, (uint8_t *)m + 20, 4));\n  SHOW(r_byte(NULL, 0, (uint8_t *)m + 99, 1, (uint8_t *)m + 4, 4, (uint8_t *)m + " i ", 4));" > caller
        texts = split("\\x80|\\xc3|\\xc3\\xa9|\\xc0\\x80|\\xed\\xa0\\x80|\\xed\\x9f\\xbf|\\xf4\\x90\\x80\\x80|\\xf4\\x8f\\xbf\\xbf|abc\\xe2\\x82|\\xe0\\x9f\\xbf|\\xf0\\x8f\\xbf\\xbf|\\xff", utf, "|")
        for (i = 1; i <= texts; i++) print "  SHOW(r_ref_text((const uint8_t *)\"" utf[i] "\", sizeof \"" utf[i] "\" - 1, NULL, 0, c, out));" > caller
        # Two reasons in one call: the first one counts.
        print "  SHOW(r_ref_text((const uint8_t *)\"\\xff\", 1, NULL, 1, c, out));\n  SHOW(r_ref_text(NULL, 1, NULL, -1, c, out));\n  SHOW(r_ref_text(NULL, 0, NULL, -1, NULL, out));\n  SHOW(r_mut_world(NULL, NULL, NULL, NULL));\n  SHOW(r_mut_world(w, w, NULL, NULL));\n  SHOW(r_mut_world((void *)m, w, NULL, NULL));" > caller
        print "  printf(\"%d %d\\n\", c[0], out[0]);\n  free(m);\n  free(work);\n  return 0;\n}" > caller
        close(library); close(caller)

        # Many parameters, none, and names.
        begin("many")
        chi("export \"m_start\";;struct EA {;^atomic_x: i64;^size_t: u8;^long: f32;^plain: i64;};struct NULLS {;^int: u8;};struct NULL {;^v: u8;};struct PRIx {;^v: [2]NULL;};struct SIGN {;^v: PRIx;};struct SIg {;^v: f32;};struct I {;^v: f64;};struct SCNa {;^v: i8;};;export \"m_none\" fn none() {};")
        chi("export \"m_names\" fn names(a: ref EA, int: ref NULLS, atomic: ref str, atomic_len: i64, atomic_y: ref SIGN, x_t: mut []SIg, default: mut [4]I, t: mut [][3][2]SCNa) -> i64 {;^return atomic_len + atomic.len;};")
        line = ""; sum = "0"; args = ""
        for (i = 1; i <= 127; i++) {
            t = type[i % types + 1]
            line = line (i > 1 ? ", " : "") "p" i ": " t
            sum = sum " + " (i % types + 1 > 8 ? "i64(p" i ")" : (t == "i64" ? "p" i : "i64(p" i ")"))
            args = args i ", "
        }
        chi("export \"m_all\" fn all(" line ") -> i64 {;^return " sum ";};")
        for (k = 1; k < 9; k++) {
            line = ""; sum = "0"
            for (i = 1; i <= k; i++) { line = line (i > 1 ? ", " : "") "p" i ": " (i % 3 == 0 ? "ref str" : (i % 3 == 1 ? "f32" : "ref []i16")); sum = sum " + " (i % 3 == 1 ? "i64(p" i ")" : "p" i ".len") }
            chi("export \"m_few" k "\" fn few" k "(" line ") -> i64 {;^return " sum ";};")
        }
        print "int main(void) {\n  int64_t n = 0;\n  int16_t shorts[4] = {1, 2, 3, 4};\n  struct struct_EA a = {1, 2, 3, 4};\n  struct NULLS b = {1};\n  struct struct_SIGN s = {{{{1}, {2}}}};\n  struct SIg g[2] = {{1}, {2}};\n  struct struct_I i[4] = {{1}, {2}, {3}, {4}};\n  struct struct_SCNa t[1][3][2] = {{{{1}}}};" > caller
        print "  SHOW(m_start(NULL, 0, 1048576));\n  SHOW(m_none());\n  SHOW(m_names(&a, &b, (const uint8_t *)\"abc\", 3, 4, (void *)&s, g, 2, &i, t, 1, &n));\n  printf(\"%d\\n\", (int)n);" > caller
        print "  SHOW(m_all(" args "&n));\n  printf(\"%d\\n\", (int)n);" > caller
        for (k = 1; k < 9; k++) {
            args = ""
            for (i = 1; i <= k; i++) args = args (i % 3 == 0 ? "(const uint8_t *)\"abcd\", " i % 4 : (i % 3 == 1 ? i * 10 : "shorts, " i % 4)) ", "
            print "  SHOW(m_few" k "(" args "&n));\n  printf(\"%d\\n\", (int)n);" > caller
        }
        print "  return 0;\n}" > caller
        close(library); close(caller)
    }'
