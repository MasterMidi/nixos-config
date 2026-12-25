# Sinks catalog (step S5) + CWE/OWASP map

A sink is where data does something: a query, a command, a page, a file, a
request, a model prompt. For each class: what to search, the control that
fits, and the IDs to cite. Patterns are extended regular expressions that work
in grep (`grep -rnE`) and ripgrep (`rg -n`). **A hit is a lead, not a
finding: trace its arguments.**

Adapted from Mistral Vibe's `vibe-security` plugin review method (via the
open-source port `norandom/opencode-potato`, Apache 2.0).

| Class | Fitting control | IDs |
| --- | --- | --- |
| `db_query`, `db_write` | Parameterised queries or a query builder; identifiers from an allowlist; ownership filter in the same query | CWE-89, CWE-943 |
| `shell` | No shell: argument arrays, fixed program, allowlisted arguments | CWE-78, CWE-77 |
| `html` | Framework auto-escaping; a sanitiser for HTML that must stay HTML; no raw HTML from users or models | CWE-79 |
| `file_path` | Resolve against a fixed base folder and reject anything outside it; generated file names for uploads; type and size limits | CWE-22, CWE-434 |
| `outbound_request` | Allowlist of hosts or a fixed base URL; no user-chosen scheme, host or port; no redirects to internal addresses. A deny-list of private ranges fits only if it checks every resolved address in every address family and notation, and again after each redirect | CWE-918; OWASP API7:2023 |
| `redirect` | Relative paths only or an allowlist of hosts | CWE-601 |
| `deserialization` | Safe loaders and plain data formats; never unpickle or eval request data | CWE-502 |
| `code_eval` | No evaluation of request or model data | CWE-94, CWE-95 |
| `llm_prompt` | See `ai-boundaries.md`: separate untrusted content, least-privilege tools | CWE-1427; OWASP LLM01:2025 |
| `llm_output` | Treat model output as untrusted input to the next sink | CWE-1426; OWASP LLM05:2025 |
| `secret` | Secret only on the server, never in client bundles, logs or prompts | CWE-798, CWE-200, CWE-532 |

## Search patterns

### SQL and database
- JavaScript/TypeScript: `\$queryRawUnsafe|\$executeRawUnsafe|sql\.raw|knex\.raw|sequelize\.query|\.query\([^)]*(\+|\$\{)`
- Python: `\.execute\(\s*f["']|\.execute\([^)]*["']\s*%|text\(\s*f["']|\.raw\(|\.extra\(`
- Supabase: `\.rpc\(` and `\.(or|filter)\(` with a string built from input.
- Ownership: for every write found, check the same query filters by the caller
  (`.eq('user_id', user.id)`, `where owner_id = ...`) or a policy covers it.

### Shell
- JavaScript/TypeScript: `child_process|\bexec(Sync)?\(|spawn\([^)]*shell:\s*true`
- Python: `subprocess\.(run|call|Popen|check_output)\(.*shell=True|os\.(system|popen)\(`

### HTML
- `dangerouslySetInnerHTML|\.innerHTML\s*=|v-html|\{@html|mark_safe\(|\|\s*safe\b|Markup\(|HTMLResponse\(`

### Files
- JavaScript/TypeScript: `fs\.(readFile|writeFile|createReadStream|createWriteStream|unlink|rm)|sendFile\(|path\.join\([^)]*req\.`
- Python: `open\(|FileResponse\(|send_file\(|send_from_directory\(`
- Uploads: `multer|formidable|busboy|UploadFile|request\.FILES|createSignedUploadUrl|storage\.from\(`

### Outbound requests
- `\bfetch\(|axios\.|got\(|ky\(|undici|requests\.(get|post|put|request)|httpx\.|urllib\.request|aiohttp`
- A finding needs the URL, host or path to come from input.

### Redirects
- `redirect\(|res\.redirect\(|NextResponse\.redirect\(|HttpResponseRedirect\(|RedirectResponse\(`

### Deserialization and evaluation
- `eval\(|new Function\(|vm\.run|pickle\.loads|yaml\.load\(|marshal\.loads|jsonpickle`

### Language models
- `openai|@mistralai|mistralai|anthropic|@ai-sdk|generateText|streamText|chat\.completions|langchain|llamaindex`

### Secrets
- Names: `SERVICE_ROLE|service_role|SECRET_KEY|PRIVATE_KEY|API_KEY|sk_live_|sk-[A-Za-z0-9]`
- Client exposure: the same names under `NEXT_PUBLIC_|VITE_|REACT_APP_|EXPO_PUBLIC_`, or used in a file marked `"use client"`.
- ripgrep skips hidden files (`.env*`, `.github/`) and git-ignored files by
  default: add `--hidden` for these searches. Do not open local, git-ignored
  env files: they hold real secrets and are not part of the code.
- Committed env files: `git ls-files "*.env" "*.env.*"` (an `.env.example`
  with placeholders is fine).
- Never copy a secret's value into the report: cite the file and line and
  write `<redacted>`.

## CWE / OWASP quick map

Use the closest CWE on each finding (`cwe` field, `CWE-<n>`); SARIF exporters
use it as `ruleId`. OWASP categories are for triage grouping.

| Issue under review | Example CWE | OWASP categories |
| --- | --- | --- |
| Missing or incorrect authorization for a record or action | CWE-862, CWE-863, CWE-639 | A01, API1, API5 |
| Changes to properties the caller cannot edit (mass assignment) | CWE-915 | API3 |
| Missing or incorrect authentication | CWE-306, CWE-287 | A07, API2 |
| SQL injection, OS command injection or cross-site scripting | CWE-89, CWE-78, CWE-79 | A05 |
| File access outside an allowed directory | CWE-22 | A01 |
| Server-side request forgery | CWE-918 | API7 |
| Deserialization of untrusted data or incorrect signature verification | CWE-502, CWE-347 | A08 |
| Hard-coded credentials | CWE-798 | A07 |
| Sensitive information in logs | CWE-532 | A09 |
| Unbounded resource consumption | CWE-770 | API4, LLM10 |
| Prompt injection or unsafe handling of model output | CWE-1427, CWE-1426 | LLM01, LLM05 |
| Agent tools operating with unnecessary privileges | CWE-250, CWE-269 | LLM06 |
| Model context exposes data without authorization | CWE-862, CWE-200 | LLM02 |
| CORS open to any origin with credentials | CWE-942 | A05 |
| Webhook signature not verified | CWE-345, CWE-347 | A08 |
