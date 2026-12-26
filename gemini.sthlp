{smcl}
{* *! version 2.3.8  27dec2026}{...}
{vieweralsosee "" "--"}{...}
{viewerjumpto "Syntax" "gemini##syntax"}{...}
{viewerjumpto "Description" "gemini##description"}{...}
{viewerjumpto "Options" "gemini##options"}{...}
{viewerjumpto "Examples" "gemini##examples"}{...}
{viewerjumpto "Installation Guide" "gemini##installation"}{...}
{viewerjumpto "Troubleshooting" "gemini##troubleshooting"}{...}

{title:Title}

{phang}
{bf:gemini} {hline 2} Use Gemini AI directly from the Stata command line to support research, coding, and data tasks.

{marker syntax}{...}
{title:Syntax}

{p 8 17 2}
{bf:gemini} {it:query} [{cmd:,} {it:options}]

{synoptset 25 tabbed}{...}
{synopthdr}
{synoptline}
{synopt :{opt csv}}Format results as a CSV table and import into Stata memory.{p_end}
{synopt :{opt json}}Format results as JSON and import into Stata memory (uses Stata's Python).{p_end}
{synopt :{opt clear}}Required if {cmd:csv} or {cmd:json} is used and data is already in memory.{p_end}
{synopt :{opt path(string)}}Specify the absolute path to the gemini executable.{p_end}
{synopt :{opt model(string)}}Specify the Gemini model (e.g., {cmd:gemini-2.5-flash}).{p_end}
{synopt :{opt noyolo}}Do not pass {cmd:--yolo} to the CLI (see below).{p_end}
{synoptline}
{p2colreset}{...}

{marker description}{...}
{title:Description}

{pstd}
{cmd:gemini} integrates the Gemini CLI with Stata. It allows you to perform live web searches, 
generate synthetic datasets, get coding assistance, and extract structured data directly into Stata 
using Google's Gemini models. This command requires Stata 16 or later, and the
{cmd:@google/gemini-cli} installed on your system.

{pstd}
The answer is printed as the CLI returns it, without its blank lines: SMCL is not interpreted, and quotes,
apostrophes and backticks are shown as is. Lines between {cmd:BEGIN_DATA} and {cmd:END_DATA}
are used as the data instead of being printed (see {it:Data files} below).
The CLI's error stream is read separately; routine CLI notices (retry messages, stack
frames, color-support warnings) are hidden from it. When the CLI returns no answer at all,
its whole error stream is shown so you can see why.

{pstd}
On macOS and Linux the query is passed to the CLI inside single quotes, so text such as
{cmd:$5} or {cmd:$(...)} reaches Gemini as written and is never run by the shell. Stata
itself replaces a global such as {cmd:$HOME} and a macro such as {cmd:`x'} before
{cmd:gemini} starts; to ask about one, type a backslash first: {cmd:\$HOME}, {cmd:\`x'}.
On Windows, double quotes inside the query are changed to single quotes before the call, and
the Windows shell replaces a name between percent signs, such as {cmd:%TEMP%}.

{pstd}
{bf:Agent actions (--yolo).} By default {cmd:gemini} runs the CLI as
{cmd:gemini --yolo -p} {it:prompt}. {cmd:--yolo} tells the CLI to approve its own tool
actions without asking, which lets it run web searches and fetch pages, but also lets it run
shell commands and write files in Stata's working folder if the model decides to. Use
{opt noyolo} to turn this off; plain questions still work, but some tools may then be
unavailable.

{pstd}
{bf:Errors.} If the CLI cannot be started or exits with a non-zero status (for example when
it is not signed in), {cmd:gemini} shows the CLI's full error output and exits with r(498).
With {opt csv} or {opt json}, a response without a complete {cmd:BEGIN_DATA}...{cmd:END_DATA}
block, with more than one, or with an empty table, exits with r(459) and leaves the data in memory unchanged.

{pstd}
{bf:Data files.} With {opt csv} or {opt json}, {cmd:gemini} asks Gemini to wrap the table in
the markers {cmd:BEGIN_DATA} and {cmd:END_DATA}. Markdown fence lines (lines that start with
three backticks) inside the block are dropped, and a marker may share a line with data. The
block is saved as {cmd:gemini_data.csv} or {cmd:gemini_data.json} in the working folder
(replacing any file of that name) and then imported with
{cmd:import delimited ..., varnames(1) encoding("utf-8") bindquote(strict) asdouble}, so accented
text and quoted fields with line breaks are read correctly and decimals keep double precision.
Codes with leading zeros, such as ZIP codes, become numbers; import the saved file with
{cmd:stringcols()} to keep the zeros. A plain query writes no files.

{marker options}{...}
{title:Options}

{phang}
{opt csv}: Instructs Gemini to return data in CSV format, which is then automatically imported into Stata.

{phang}
{opt json}: Instructs Gemini to return data in JSON format. The JSON is converted by Stata's own Python integration (see {help python}) using only the Python standard library, so no extra packages are needed. A JSON array of objects gives one observation per object; an object of objects gives one observation per key, with the key stored in variable {cmd:key}. Nested values are stored as JSON text.

{phang}
{opt clear}: Standard Stata option to clear existing data from memory before importing new results. Without it, data in memory are kept and the import stops with r(4); the reply is already saved in {cmd:gemini_data.csv} or {cmd:gemini_data.json}.

{phang}
{opt path(string)}: Use this if the command cannot find your {cmd:gemini} installation. Provide the full path (e.g., {cmd:/usr/local/bin/gemini} or {cmd:C:\Users\Name\AppData\Roaming\npm\gemini.cmd}).

{phang}
{opt model(string)}: Specify the model to use, for example {cmd:gemini-2.5-flash} (fast) or {cmd:gemini-2.5-pro} (complex tasks). Model names change over time; run {cmd:gemini} in a terminal to see the models your account offers.

{phang}
{opt noyolo}: Run the CLI without {cmd:--yolo}, so it does not approve its own tool actions. See {it:Agent actions} above.

{marker changes}{...}
{title:Changes}

{phang}2.3.8 (27dec2026): {opt csv} and {opt json} read replies with lines of any length, and a
{opt json} reply with an empty table returns r(459).{p_end}

{phang}2.3.7 (27dec2026): {opt csv} and {opt json} accept one complete table. A
reply that has no {cmd:END_DATA} line, or that has two tables, returns r(459).{p_end}

{phang}2.3.6 (27dec2026): {opt csv} and {opt json} import decimals in double
precision.{p_end}

{phang}2.3.5 (18nov2026): works in Stata's working folder with newer Gemini CLI
releases, which ask for a trusted workspace, on Windows, macOS, and Linux.{p_end}

{phang}2.3.4 (09nov2026): the shell does not expand {cmd:$} or backticks in the query. {opt path()} accepts spaces. {opt csv} and {opt json} read
fenced or inline data as UTF-8, and {opt json} uses Stata's Python without pandas.
A CLI error returns r(498), and a csv or json reply without data returns r(459).
New {opt noyolo} option.{p_end}

{phang}2.3.3 (09nov2026): answers print in full, including lines with quotation
marks. When the CLI returns no answer, its own message is shown.{p_end}

{marker examples}{...}
{title:Examples}

{dlgtab:1. General Research}
{phang2}{cmd:. gemini "What are the current top 5 largest cities in Texas by population?"}{p_end}

{dlgtab:2. Data Extraction}
{phang2}{cmd:. gemini "List the top 5 largest cities in Texas with their 2020 and 2024 estimated population", csv clear}{p_end}

{dlgtab:3. Synthetic Data}
{phang2}{cmd:. gemini "Generate a synthetic dataset of 100 observations with 'age', 'income', and 'education' (HS, College, Grad)", csv clear}{p_end}

{dlgtab:4. Stata Coding Help}
{phang2}{cmd:. gemini "How do I use the -margins- command after a probit regression with an interaction term?"}{p_end}

{marker installation}{...}
{title:Installation Guide}

{pstd}This command is a wrapper for the {bf:Gemini CLI}. You MUST install the CLI first.{p_end}

{dlgtab:Step 1: Install Node.js}
{pstd}{bf:macOS}: Install via Homebrew: {cmd:brew install node}{p_end}
{pstd}{bf:Windows}: Download the installer from {browse "https://nodejs.org/"} (LTS version recommended).{p_end}
{pstd}{bf:Linux (Ubuntu/Debian)}: {cmd:sudo apt update && sudo apt install nodejs npm}{p_end}

{dlgtab:Step 2: Install Gemini CLI}
{pstd}Open your terminal (Terminal on Mac/Linux, PowerShell on Windows) and run:{p_end}
{pmore}{cmd:npm install -g @google/gemini-cli}{p_end}

{dlgtab:Step 3: Authentication}
{pstd}In your terminal, run:{p_end}
{pmore}{cmd:gemini}{p_end}
{pstd}Follow the prompts to log in to your Google account and authorize the CLI. Google does not accept every type of account; see {it:Troubleshooting} below.{p_end}
{pstd}The CLI also accepts a Gemini API key, which it reads from the environment variable
{cmd:GEMINI_API_KEY}. Set the variable where Stata can see it: in your system's settings, in
the {cmd:.gemini/.env} file of your home folder, or in the terminal from which you start Stata.{p_end}

{marker troubleshooting}{...}
{title:Troubleshooting}

{phang}{bf:Command not found in Stata}{p_end}
{pstd}Stata's {cmd:shell} environment may have a different PATH than your terminal. 
Run {cmd:which gemini} (Mac/Linux) or {cmd:where gemini} (Windows) in your terminal to find the path, then use the {cmd:path()} option in Stata:{p_end}
{pmore}{cmd:gemini "test", path("/usr/local/bin/gemini")}{p_end}

{phang}{bf:Permission Errors (Mac/Linux)}{p_end}
{pstd}If {cmd:npm install} fails, avoid {cmd:sudo}. Use a version manager such as {cmd:nvm}, or
change npm's global folder.{p_end}

{phang}{bf:Execution Policy (Windows)}{p_end}
{pstd}If PowerShell blocks the script, run PowerShell as Administrator and execute:{p_end}
{pmore}{cmd:Set-ExecutionPolicy RemoteSigned -Scope CurrentUser}{p_end}

{phang}{bf:JSON Import Fails}{p_end}
{pstd}Ensure Stata's Python integration works ({cmd:python query}; see {help python}). If the
JSON itself is invalid, the conversion error is shown and the JSON is left in
{cmd:gemini_data.json}.{p_end}

{phang}{bf:"This client is no longer supported" (personal Google accounts)}{p_end}
{pstd}Since June 2026 Google does not accept free personal accounts or Google AI Pro and Ultra
plans in the Gemini CLI, and {cmd:gemini} then stops with r(498). A Gemini API key can be
used instead (see {it:Step 3: Authentication} above). Google's Antigravity CLI ({cmd:agy}) is another
choice. Find its path with {cmd:which agy} (Mac/Linux) or {cmd:where agy} (Windows) and
add {opt noyolo}, because {cmd:agy} does not accept {cmd:--yolo}:{p_end}
{pmore}{cmd:gemini "test", path("/Users/me/.local/bin/agy") noyolo}{p_end}
{pstd}Neither CLI works where Google blocks its AI services.{p_end}

{phang}{bf:"Shell failed to create output file" r(601), or other errors on Windows}{p_end}
{pstd}Run the lines below from a do-file and keep the log. Each step writes to a file and
{cmd:type}s it back, because on Windows the output of {cmd:shell} goes to a window that
closes at once.{p_end}

{p 8 8 2}{cmd:about}{break}
{cmd:display c(os) " / " c(osdtl)}{break}
{cmd:display c(tmpdir)}{break}
{cmd:which gemini}{p_end}

{p 8 8 2}{cmd:* 1. Can Stata's shell write a file at all?}{break}
{cmd:shell echo hi > "`c(tmpdir)'gem1.txt"}{break}
{cmd:type "`c(tmpdir)'gem1.txt"}{p_end}

{p 8 8 2}{cmd:* 2. The same command pattern gemini uses}{break}
{cmd:shell set "X=1" && call "where" gemini > "`c(tmpdir)'gem2.txt" 2>&1}{break}
{cmd:type "`c(tmpdir)'gem2.txt"}{p_end}

{p 8 8 2}{cmd:* 3. Is the Gemini CLI found, and does it run?}{break}
{cmd:shell gemini --version > "`c(tmpdir)'gem3.txt" 2>&1}{break}
{cmd:type "`c(tmpdir)'gem3.txt"}{p_end}

{p 8 8 2}{cmd:* 4. The exact command gemini sends}{break}
{cmd:set trace on}{break}
{cmd:set tracedepth 1}{break}
{cmd:capture noisily gemini "hi"}{break}
{cmd:set trace off}{p_end}
{pstd}If step 1 fails, Stata cannot write to its temporary folder through {cmd:shell} (for
example, a user name with non-ASCII characters, or a locked-down computer). If step 1 works
and step 2 fails, the command pattern is the problem. Step 3 shows whether the CLI is found
and runs, and step 4 shows whether it is signed in. In step 4, the trace line that starts with {cmd:= shell} is the exact command
sent to the operating system. Please include the log when you report a problem.{p_end}

{marker alternative}{...}
{title:Alternative 'stata_ai' (Local LLM via Ollama)}

{pstd}
If your queries may not leave your computer, you can install and run a local LLM on macOS with Ollama.
{p_end}

{pstd}
Copy and paste the following block into your Terminal. This script will install Ollama, download the Gemma 3 model, and set up a {cmd:stata_ai} alias for your terminal. Stata's {cmd:shell} does not load terminal aliases, so from Stata call Ollama directly, for example {cmd:!ollama run gemma3:12b "your query"}.
{p_end}

{pmore}
{it:# Install Ollama runner} {break}
{cmd:brew install ollama} {break}
{break}
{it:# Start Ollama in the background} {break}
{cmd:nohup ollama serve > /dev/null 2>&1 &} {break}
{break}
{it:# Pull Gemma 3 (12B)} {break}
{cmd:ollama pull gemma3:12b} {break}
{break}
{it:# Create a 'stata_ai' alias for precision} {break}
{cmd:alias stata_ai='ollama run gemma3:12b "Act as an expert Stata programmer. Provide only the code, no explanation unless asked. My query: "'}
{p_end}

{pstd}
After the download, Gemma 3 runs on your own computer and the queries stay there.{p_end}


{title:Author}

{pstd}Eric A. Booth, Sr Researcher{p_end}
{pstd}eric.a.booth@gmail.com{p_end}
{pstd}Texas 2036 ({browse "https://texas2036.org/"}){p_end}
{pstd}{browse "https://github.com/ericabooth/Gemini-stata"}{p_end}
