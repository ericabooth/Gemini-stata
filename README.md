# gemini-stata

Use Google's Gemini models from the Stata command line, through the Gemini CLI, for research, coding, and data tasks. You need a Gemini API key, or a Google account that the Gemini CLI accepts. Since June 2026 Google does not accept free personal accounts or Google AI Pro and Ultra plans in the CLI (see [Troubleshooting](#troubleshooting)).

## Overview

`gemini` is a Stata command that wraps the official [Gemini CLI](https://github.com/google-gemini/gemini-cli). It allows you to:
- Perform live web searches for data and facts.
- Generate synthetic datasets for testing.
- Get help with Stata syntax and coding logic.
- Extract structured data (CSV/JSON) directly into Stata memory.

## Prerequisites

This command requires Stata 16 or later, and the **Gemini CLI** installed and authenticated on your system.

### 1. Install Node.js
- **macOS**: `brew install node`
- **Windows**: Download the installer from [nodejs.org](https://nodejs.org/).
- **Linux**: Use your package manager, e.g., `sudo apt install nodejs npm`.

### 2. Install Gemini CLI
Run the following in your terminal:
```bash
npm install -g @google/gemini-cli
```

### 3. Authenticate
Run `gemini` in your terminal and follow the login prompts to authorize your Google account. The CLI also accepts a Gemini API key, which it reads from the environment variable `GEMINI_API_KEY`. Set the variable where Stata can see it: in your system's settings, in the `.gemini/.env` file of your home folder, or in the terminal from which you start Stata.

## Installation in Stata

```stata
ssc install gemini
```

SSC can be a release behind this page; type `which gemini` to see your version. To install the current version from GitHub:

```stata
net install gemini, from("https://raw.githubusercontent.com/ericabooth/Gemini-stata/main/") replace
discard
which gemini
help gemini
```

To install by hand instead, copy `gemini.ado` and
`gemini.sthlp` into the `g/` folder of your PLUS directory (type `sysdir` in
Stata to see where PLUS is).

## Usage

### Basic Query
```stata
gemini "What is the capital of France?"
```

### Data Extraction to Stata
```stata
gemini "List the top 5 largest cities in Texas with their 2020 population", csv clear
```

### Stata Help
```stata
gemini "How do I use the margins command after a probit regression?"
```

## What gemini does on your machine

- **The query is passed as Stata sends it.** On macOS and Linux it goes to the
  CLI in single quotes, so the shell does not expand or run `$5`, `$(...)` or
  backticks. Stata itself replaces a global such as `$HOME` and a macro such as
  `` `x' `` before `gemini` starts; to ask about one, type a backslash first:
  `\$HOME`, `` \`x' ``. On Windows, double quotes in the query become single quotes, and
  the Windows shell replaces a name between percent signs, such as `%TEMP%`.
- **`--yolo` is on by default.** The CLI is run as `gemini --yolo -p ...`, which
  lets it approve its own tool actions (web search and page fetches, but also
  shell commands and file writes in Stata's working folder). Add the `noyolo`
  option to turn this off.
- **Data files.** With `csv` or `json`, Gemini is asked to wrap the table in
  `BEGIN_DATA` / `END_DATA` markers. The block is saved as `gemini_data.csv` or
  `gemini_data.json` in the working folder (replacing a file of that name) and
  imported with `encoding("utf-8")`, `bindquote(strict)`, and `asdouble`. A plain query
  writes no files.
- **JSON** is converted by Stata's own Python (`python query`), using only the
  standard library; pandas is not needed.
- **Errors.** A missing or failing CLI (for example, not signed in) stops with
  `r(498)` and shows the CLI's full error output. A `csv`/`json` request that
  returns no complete data block, more than one, or an empty table stops with `r(459)` and
  leaves the data in memory as they were.

## Troubleshooting

### "gemini" command not found
If Stata can't find the executable, find its path in your terminal:
- **Mac/Linux**: `which gemini`
- **Windows**: `where gemini`

Then specify the path in Stata:
```stata
gemini "test", path("/usr/local/bin/gemini")
```

### Permission Errors
On Mac/Linux, if `npm install` fails, avoid `sudo` by using a version manager like `nvm` or by changing your npm global directory.

### Windows Execution Policy
If PowerShell blocks the script, run this as Administrator:
```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### "This client is no longer supported" (personal Google accounts)
Since June 2026 Google does not accept free personal accounts or Google AI Pro and Ultra plans in the Gemini CLI, and `gemini` then stops with `r(498)`. A Gemini API key can be used instead (see [Authenticate](#3-authenticate)). Google's Antigravity CLI (`agy`) is another choice. Find its path with `which agy` (Mac/Linux) or `where agy` (Windows), and add `noyolo`, because `agy` does not accept `--yolo`:
```stata
gemini "test", path("/Users/me/.local/bin/agy") noyolo
```
Neither CLI works where Google blocks its AI services.

### "Shell failed to create output file" r(601), or other errors on Windows
Run these lines from a do-file and keep the log. Each step writes to a file and `type`s it back, because on Windows the output of `shell` goes to a window that closes at once.
```stata
about
display c(os) " / " c(osdtl)
display c(tmpdir)
which gemini

* 1. Can Stata's shell write a file at all?
shell echo hi > "`c(tmpdir)'gem1.txt"
type "`c(tmpdir)'gem1.txt"

* 2. The same command pattern gemini uses
shell set "X=1" && call "where" gemini > "`c(tmpdir)'gem2.txt" 2>&1
type "`c(tmpdir)'gem2.txt"

* 3. Is the Gemini CLI found, and does it run?
shell gemini --version > "`c(tmpdir)'gem3.txt" 2>&1
type "`c(tmpdir)'gem3.txt"

* 4. The exact command gemini sends
set trace on
set tracedepth 1
capture noisily gemini "hi"
set trace off
```
- **Step 1 fails:** Stata cannot write to its temporary folder through `shell` (for example, a user name with non-ASCII characters, or a locked-down computer).
- **Step 1 works, step 2 fails:** the command pattern is the problem.
- **Step 3** shows whether the CLI is found and runs. Step 4 shows whether it is signed in.
- **Step 4:** the trace line that starts with `= shell` is the exact command sent to the operating system.

Please include the log when you report a problem.

## Alternative 'stata_ai': Local LLM (macOS)

If your queries may not leave your computer, you can run a local LLM with **Ollama** from your terminal.

### Installation & Setup
Copy and paste the following into your Terminal:

```bash
# Install Ollama runner
brew install ollama

# Start Ollama in the background
nohup ollama serve > /dev/null 2>&1 &

# Pull Gemma 3 (12B)
ollama pull gemma3:12b

# Create a 'stata_ai' alias for precision
alias stata_ai='ollama run gemma3:12b "Act as an expert Stata programmer. Provide only the code, no explanation unless asked. My query: "'
```
Run `stata_ai "query here"` from the terminal. Stata's `shell` does not load
terminal aliases, so from Stata call Ollama directly:
`!ollama run gemma3:12b "query here"`.

After the download, Gemma 3 runs on your own computer and the queries stay there.

## Changelog

- **2.3.8** (2026-12-27): `csv` and `json` read replies with lines of any length, and a `json` reply with an empty table returns `r(459)`.
- **2.3.7** (2026-12-27): `csv` and `json` accept one complete table. A reply that has no `END_DATA` line, or that has two tables, returns `r(459)`.
- **2.3.6** (2026-12-27): `csv` and `json` import decimals in double precision.
- **2.3.5** (2026-11-18): works in Stata's working folder with newer Gemini CLI releases, which ask for a trusted workspace, on Windows, macOS, and Linux.
- **2.3.4** (2026-11-09): the shell does not expand `$` or backticks in the query. `path()` accepts spaces. `csv` and `json` read fenced or inline data as UTF-8, and `json` uses Stata's Python without pandas. A CLI error returns `r(498)`, and a `csv` or `json` reply without data returns `r(459)`. New `noyolo` option.
- **2.3.3** (2026-11-09): answers print in full, including lines with quotation marks. When the CLI returns no answer, its own message is shown.

## Author
**Eric A. Booth**  
Sr Researcher, Texas 2036 ([texas2036.org](https://texas2036.org/))  
eric.a.booth@gmail.com  
GitHub: [ericabooth/Gemini-stata](https://github.com/ericabooth/Gemini-stata)
