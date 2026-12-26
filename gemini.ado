*! version 2.3.8  27dec2026
*! Eric A. Booth, Sr Researcher, Texas 2036
*
* Versions
*   2.3.8  27dec2026  csv and json read replies with lines of any length; an
*                     empty json table stops with r(459)
*   2.3.7  27dec2026  csv and json accept one complete table: a reply with no
*                     END_DATA line, or with two tables, stops with r(459)
*   2.3.6  27dec2026  csv and json import decimals in double precision
*   2.3.5  18nov2026  sets GEMINI_CLI_TRUST_WORKSPACE=true, which newer CLIs ask
*                     for in headless runs; Windows shell line uses call
*   2.3.4  09nov2026  the shell expands nothing in the prompt; path() accepts spaces; csv
*                     and json read fenced or inline data as UTF-8; json needs no
*                     pandas; r(498) for a CLI error, r(459) for no data; noyolo
*   2.3.3  09nov2026  answers printed by Mata; the CLI's message shown when it
*                     returns no answer
*   2.3.2  27apr2026  earlier release
program define gemini
    version 16.0
    syntax [anything(name=query)], [CSV JSON Clear PATH(string) MODEL(string) NOYOLO]

    display as text "gemini v2.3.8"
    local iswin = (c(os) == "Windows")

    mata: st_local("isempty", strofreal(_gemini_query() == ""))
    if `isempty' {
        display as error "Please provide a search query."
        exit 198
    }
    if "`csv'" != "" & "`json'" != "" {
        display as error "options csv and json may not be combined"
        exit 198
    }

    * 1. Path Setup
    local gemcmd "gemini"
    if `"`path'"' != "" local gemcmd `"`path'"'
    else {
        if !`iswin' {
            capture confirm file "/opt/homebrew/bin/gemini"
            if _rc == 0 local gemcmd "/opt/homebrew/bin/gemini"
            else {
                capture confirm file "/usr/local/bin/gemini"
                if _rc == 0 local gemcmd "/usr/local/bin/gemini"
            }
        }
    }
    local yolo = cond("`noyolo'" == "", "--yolo", "")
    local datamode = cond("`csv'" != "", "csv", cond("`json'" != "", "json", ""))

    * 2-3. Prompt and shell command are built in Mata, so no part of the
    * query is expanded again by Stata or by the shell.
    tempfile rawout rawerr rawst
    local outfile : copy local rawout
    local errfile : copy local rawerr
    local stfile  : copy local rawst
    mata: _gemini_cmd(`iswin')

    display as text "Consulting Gemini CLI..."
    mata: display("Command: " + st_local("dispcmd"), 1)

    * 4. Execution
    shell `macval(shcmd)'

    * 5. Validation & Parsing
    capture confirm file "`outfile'"
    if _rc {
        display as error "Error: Shell failed to create output file."
        exit 601
    }
    mata: _gemini_status(st_local("stfile"))

    tempfile rawdata
    local datafile : copy local rawdata
    if "`datamode'" == "" local datafile ""

    * The answer goes through Mata so that no response text is ever placed
    * inside a Stata string or macro expansion (quotes, apostrophes and
    * backticks in answers are common in Stata coding help).
    mata: _gemini_route(st_local("outfile"), st_local("datafile"))
    local failed = ("`clistatus'" != "0")
    capture confirm file "`errfile'"
    if !_rc {
        mata: _gemini_stderr(st_local("errfile"), (`shown' == 0 & `found_any' == 0) | `failed')
    }
    if `failed' {
        if "`clistatus'" == "." local clistatus "unknown"
        display as error "The Gemini CLI did not run successfully (exit status `clistatus')."
        display as error "Check path() and that the CLI is installed and signed in (run gemini in a terminal)."
        exit 498
    }

    * 6. Memory Import
    if "`datamode'" == "" exit

    if !`found_any' | "`problem'" != "" {
        if "`problem'" == "open" {
            display as error "The reply has no END_DATA line, so its table may be incomplete. It was not imported."
        }
        else if "`problem'" == "two" {
            display as error "The reply has more than one table. It was not imported; ask for a single table."
        }
        else display as error "No structured data found in the response."
        display as text "Full output from Gemini:"
        type "`outfile'"
        exit 459
    }

    local savedata "gemini_data.`datamode'"
    display as yellow _n "--- Data Processing ---"
    local shownfile "`savedata'"
    capture copy "`datafile'" "`savedata'", replace
    if _rc {
        local shownfile : copy local datafile
        display as text "Note: could not write `savedata' in the working folder; importing from a temporary copy."
    }
    else {
        display as text "Data saved to: " as result `"{browse `"`c(pwd)'/`savedata'"':`savedata'}"'
    }

    if "`datamode'" == "csv" {
        local impfile : copy local datafile
    }
    else {
        display as text "Converting JSON with Stata's Python..."
        tempfile rawcsv rawpy
        local impfile : copy local rawcsv
        local pyfile "`rawpy'.py"
        mata: _gemini_pyscript(st_local("pyfile"))
        capture noisily python script "`pyfile'", args(`"`datafile'"' `"`impfile'"')
        local pyrc = _rc
        capture erase "`pyfile'"
        capture confirm file "`impfile'"
        if `pyrc' | _rc {
            display as error "JSON import failed."
            if `pyrc' {
                display as text "Stata's Python could not convert the data (see the message above, and {stata python query})."
            }
            if "`shownfile'" == "`savedata'" display as text "The JSON returned by Gemini is in `savedata'."
            exit cond(`pyrc', `pyrc', 459)
        }
    }

    if "`datamode'" == "csv" {
        display as text `"import delimited "`shownfile'", varnames(1) encoding("utf-8") bindquote(strict) asdouble `clear'"'
    }
    if "`clear'" != "" preserve
    import delimited using "`impfile'", varnames(1) encoding("utf-8") bindquote(strict) asdouble `clear'
    if c(k) == 0 | _N == 0 {
        display as error "The reply has a table with no rows. It was not imported."
        exit 459
    }
    if "`clear'" != "" restore, not
    display as text "Data successfully imported from `=upper("`datamode'")'."
end

mata:
// Single-quote a string for sh/zsh: nothing inside is expanded.
string scalar _gemini_sq(string scalar s)
{
    string scalar q
    q = char(39)
    return(q + subinstr(s, q, q + char(92) + q + q) + q)
}

// Double-quote a string for cmd.exe (double quotes inside are replaced).
string scalar _gemini_dq(string scalar s)
{
    return(char(34) + subinstr(s, char(34), char(39)) + char(34))
}

// The query without its outer quotation marks.
string scalar _gemini_query()
{
    string scalar query

    query = strtrim(st_local("query"))
    if (strlen(query) >= 2 & substr(query, 1, 1) == char(34) &
        substr(query, -1, 1) == char(34)) {
        query = substr(query, 2, strlen(query) - 2)
    }
    else if (strlen(query) >= 4 & substr(query, 1, 2) == char(96) + char(34) &
        substr(query, -2, 2) == char(34) + char(39)) {
        query = substr(query, 3, strlen(query) - 4)
    }
    return(strtrim(query))
}

// Build the prompt and the shell command from the caller's locals and
// return them in locals shcmd (to run) and dispcmd (to show).
void _gemini_cmd(real scalar iswin)
{
    string scalar query, prompt, mode, gem, model, yolo, out, err, st
    string scalar cmd, disp, dol

    query = _gemini_query()
    prompt = "Query: " + query + ". "
    mode = st_local("datamode")
    if (mode == "csv") {
        prompt = prompt + " Return results as a flat CSV table only (with headers). " +
            "Wrap table with markers BEGIN_DATA and END_DATA, each on its own line. No markdown."
    }
    else if (mode == "json") {
        prompt = prompt + " Return results as a flat JSON array of objects only. " +
            "Wrap table with markers BEGIN_DATA and END_DATA, each on its own line. No markdown."
    }
    gem   = st_local("gemcmd")
    model = st_local("model")
    yolo  = st_local("yolo")
    out   = st_local("outfile")
    err   = st_local("errfile")
    st    = st_local("stfile")
    dol   = char(36)

    if (iswin) {
        // Start with "call" so the line never begins with a quote: cmd /c
        // strips a leading quote and the last quote only when the line
        // starts with one, and whether Stata adds its own outer pair is
        // not documented. "call" also runs the npm gemini.cmd shim and
        // passes its exit status to && and ||.
        cmd = "set " + char(34) + "GEMINI_CLI_TRUST_WORKSPACE=true" + char(34) +
            " && call " + _gemini_dq(gem)
        if (model != "") cmd = cmd + " -m " + _gemini_dq(model)
        if (yolo != "")  cmd = cmd + " " + yolo
        cmd = cmd + " -p " + _gemini_dq(prompt) +
            " > " + _gemini_dq(out) + " 2> " + _gemini_dq(err) +
            " && (echo 0)> " + _gemini_dq(st) + " || (echo 1)> " + _gemini_dq(st)
    }
    else {
        cmd = "export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:" +
            dol + "PATH; export GEMINI_CLI_TRUST_WORKSPACE=true; " + _gemini_sq(gem)
        if (model != "") cmd = cmd + " -m " + _gemini_sq(model)
        if (yolo != "")  cmd = cmd + " " + yolo
        cmd = cmd + " -p " + _gemini_sq(prompt) +
            " > " + _gemini_sq(out) + " 2> " + _gemini_sq(err) +
            "; echo " + dol + "? > " + _gemini_sq(st)
    }
    disp = gem + (model != "" ? " -m " + model : "") + (yolo != "" ? " " + yolo : "") + " -p ..."
    st_local("shcmd", cmd)
    st_local("dispcmd", disp)
}

// Read one whole line, without its line end.  fget() and fgetnl() stop at
// 32,768 bytes, and a JSON reply is often one longer line.
string matrix _gemini_getline(real scalar fh)
{
    string matrix part
    string scalar line

    part = fgetnl(fh)
    if (part == J(0, 0, "")) return(part)
    line = ""
    while (part != J(0, 0, "")) {
        if (substr(part, -1, 1) == char(10)) {
            return(line + substr(part, 1, strlen(part) - 1))
        }
        line = line + part
        part = fgetnl(fh)
    }
    return(line)
}

// Read the CLI exit status written by the shell into local clistatus
// ("." when the status file is missing or unreadable).
void _gemini_status(string scalar fn)
{
    real scalar fh, v
    string scalar line

    v = .
    if (fileexists(fn)) {
        fh = _fopen(fn, "r")
        if (fh >= 0) {
            line = fget(fh)
            fclose(fh)
            if (line != J(0, 0, "")) v = strtoreal(strtrim(line))
        }
    }
    st_local("clistatus", strofreal(v))
}

// Route the CLI's stdout. With savefn non-empty, lines between BEGIN_DATA
// and END_DATA are written to savefn (markdown fence lines are skipped, and
// a marker may share a line with data). Every other non-blank line is
// printed as is (no SMCL, no filtering). Sets locals found_any and shown,
// and problem: "open" when the last block has no END_DATA, "two" when more
// than one block has data.
void _gemini_route(string scalar infn, string scalar savefn)
{
    real scalar fin, fout, inside, found, shown, n, blocks, here
    string scalar line, t
    string matrix eof

    eof = J(0, 0, "")
    inside = 0
    found = 0
    shown = 0
    blocks = 0
    here = 0
    fout = -1
    fin = _fopen(infn, "r")
    if (fin < 0) {
        errprintf("Could not open output file.\n")
        exit(601)
    }
    if (savefn != "") {
        if (fileexists(savefn)) unlink(savefn)
        fout = _fopen(savefn, "w")
        if (fout < 0) {
            fclose(fin)
            errprintf("Could not write %s.\n", savefn)
            exit(603)
        }
    }
    while ((line = _gemini_getline(fin)) != eof) {
        line = subinstr(line, char(13), "")
        t = strtrim(line)
        if (fout < 0) {
            if (t != "" & t != "Loaded cached credentials.") {
                display(line, 1)
                shown++
            }
            continue
        }
        if (!inside & substr(t, 1, 10) == "BEGIN_DATA") {
            inside = 1
            here = 0
            t = strtrim(substr(t, 11, .))
            line = t
            if (t == "") continue
        }
        if (inside) {
            // END_DATA ends the block at the start of a line (whatever
            // follows it) or at the end of one (as in "3,4 END_DATA."), but
            // not inside a longer word (a variable named TREND_DATA).
            n = 0
            if (regexm(t, "^[*_# ]*END_DATA")) n = 1
            else if (regexm(t, "(^|[^A-Za-z_])END_DATA[^A-Za-z0-9]*$")) n = strrpos(t, "END_DATA")
            if (n) {
                inside = 0
                t = strtrim(substr(t, 1, n - 1))
                line = t
                if (t == "") continue
            }
            if (substr(t, 1, 3) == char(96) * 3) continue
            fput(fout, line)
            found = 1
            if (!here) blocks++
            here = 1
        }
        else if (t != "" & t != "Loaded cached credentials.") {
            display(line, 1)
            shown++
        }
    }
    fclose(fin)
    if (fout >= 0) fclose(fout)
    st_local("problem", inside ? "open" : (blocks > 1 ? "two" : ""))
    st_local("found_any", strofreal(found))
    st_local("shown", strofreal(shown))
}

// Print the CLI's stderr. Known CLI noise (retry notices, stack frames,
// error-object fields) is dropped unless showall is nonzero, which is used
// when the CLI failed or printed no answer at all so the user can see why.
void _gemini_stderr(string scalar fn, real scalar showall)
{
    real scalar fh, i, skip
    string scalar line, t
    string matrix eof
    string rowvector pat

    eof = J(0, 0, "")
    pat = ("Warning:*", "*color support*", "Attempt*", "Retrying*",
           "at *", "*cause:*", "*code:*", "*message:*", "*[Object]*",
           "Loaded cached credentials.*")
    fh = _fopen(fn, "r")
    if (fh < 0) return
    while ((line = _gemini_getline(fh)) != eof) {
        line = subinstr(line, char(13), "")
        t = strtrim(line)
        if (t == "") continue
        skip = 0
        if (!showall) {
            for (i = 1; i <= cols(pat); i++) {
                if (strmatch(t, pat[i])) {
                    skip = 1
                    break
                }
            }
        }
        if (!skip) display(line, 1)
    }
    fclose(fh)
}

// Write the JSON-to-CSV converter run by -python script-. It uses only the
// Python standard library. A JSON array of objects gives one row per
// object; an object of objects gives one row per key (the key is stored in
// variable key); an object of lists is read column-wise. Nested values are
// stored as JSON text.
void _gemini_pyscript(string scalar fn)
{
    real scalar fh
    string colvector L
    real scalar i

    L = ("import sys, json, csv" \
         "src, dst = sys.argv[1], sys.argv[2]" \
         "with open(src, encoding='utf-8-sig') as f:" \
         "    obj = json.load(f)" \
         "if isinstance(obj, dict):" \
         "    vals = list(obj.values())" \
         "    if vals and all(isinstance(v, dict) for v in vals):" \
         "        obj = [dict([('key', k)] + list(v.items())) for k, v in obj.items()]" \
         "    elif vals and all(isinstance(v, list) for v in vals):" \
         "        n = max(len(v) for v in vals)" \
         "        obj = [dict((k, v[i] if i < len(v) else None) for k, v in obj.items()) for i in range(n)]" \
         "    else:" \
         "        obj = [obj]" \
         "if not isinstance(obj, list):" \
         "    obj = [obj]" \
         "rows = [r if isinstance(r, dict) else {'value': r} for r in obj]" \
         "cols = []" \
         "for r in rows:" \
         "    for k in r:" \
         "        if k not in cols:" \
         "            cols.append(k)" \
         "def cell(v):" \
         "    if v is None:" \
         "        return ''" \
         "    if isinstance(v, (dict, list)):" \
         "        return json.dumps(v, ensure_ascii=False)" \
         "    return str(v)" \
         "with open(dst, 'w', encoding='utf-8', newline='') as f:" \
         "    w = csv.writer(f)" \
         "    w.writerow([str(c) for c in cols])" \
         "    for r in rows:" \
         "        w.writerow([cell(r.get(c)) for c in cols])")
    if (fileexists(fn)) unlink(fn)
    fh = fopen(fn, "w")
    for (i = 1; i <= rows(L); i++) fput(fh, L[i])
    fclose(fh)
}
end
