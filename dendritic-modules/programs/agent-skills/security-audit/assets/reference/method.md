# Review method (code areas)

Adapted from the review method of Mistral Vibe's `vibe-security` plugin (via
the open-source port `norandom/opencode-potato`, Apache 2.0). Two procedures
share one set of records: **S0–S9** scan a whole repository, **D0–D6** review
a change. Work through the steps in order, write records as you go (under
`reports/raw/<area>/`), and keep each pass narrow.

Tools: only reading files, listing them, searching them (grep or ripgrep),
and read-only git commands (`git status`, `git log`, `git diff`, `git show`,
`git rev-parse`, `git ls-files`, `git merge-base`). ripgrep skips hidden and
git-ignored files unless given `--hidden` (use it for config such as
`.github/` and `.env.example` — but never open real `.env` files, rule 2).

**Line citations.** Every `path:line` points at the line that shows the fact:
the route registration, the handler `def`/`function` line, the condition of
the check, the query of the sink. Take line numbers from a tool that prints
them (a search hit, a numbered file read), never from memory or by counting.
Multi-line statements get a range (`path:12-15`). Before reporting, re-open
every cited line and fix any number that is off.

## Whole repository: S0 to S9

### S0 Scope
- Confirm the code is local and the user's own (or one they are allowed to
  review). If the user points at a URL, a running site or someone else's
  system, stop and explain that code areas only review local source code.
- Record the commit (`git rev-parse HEAD`) and the scope. Note the paths left
  out.
- State to the user, in one line, that nothing will be executed and no remote
  system will be contacted.
- **A scope in the request wins.** When the user names folders, inventory
  entry points only inside them. Outside the scope, read only what an
  in-scope entry point needs (the middleware, router mount, auth helper,
  policy or data access function that decides its authorization, or the sink
  it reaches). Record out-of-scope folders in `coverage.not_reviewed`.
- **Large repositories.** List the top-level folders first. Without a scope
  in the request and with more than about 2,000 source files, choose the
  scope yourself (the server-side code: routes, handlers, auth, data access,
  policies, model calls), say so in `scope` and in one line to the user, and
  carry on. Skip vendored, generated, build output, test fixtures and
  documentation folders, and say so in `coverage.not_reviewed`.

### S1 System context and stacks
- Read the manifests: `package.json` (and workspace manifests),
  `pyproject.toml`, `requirements*.txt`, `go.mod`, `Gemfile`,
  `composer.json`.
- Read deployment and platform config if present: `vercel.json`,
  `netlify.toml`, `next.config.*`, `supabase/config.toml`,
  `supabase/migrations/`, `firebase.json`, `*.rules`, `Dockerfile`,
  `docker-compose*.yml`, `fly.toml`, `render.yaml`, IaC folders. Read them;
  never run them.
- Note the detected stacks; without a stack-specific recipe, use the generic
  patterns in `sinks.md` and cap the confidence of that stack's entry-point
  inventory at medium.
- Write `system_context`: two to four sentences on what the system does, who
  uses it and where it runs.

### S2 Assets and principals
- Assets: the data and capabilities worth protecting: personal data,
  credentials and tokens, payments, files, other tenants' data, admin
  functions, paid API quotas.
- Principals: everyone who can send input. Usual set: `anonymous`,
  `authenticated_user`, `admin` (or other roles found in the code), `service`
  (other backends), `webhook_sender` (per provider), `scheduler` (cron),
  `llm_agent` (a model acting with tools). Use the role names the code uses.

### S3 Inventory and role model
- **Search first, read later.** Run each inventory search that applies to the
  detected stacks once, over the scope, and record the entry points from the
  hits before opening any handler: kind, trigger, registration and handler
  `path:line`, exposure, privileged client. Number them `EP-<n>`.
- **Rows are deterministic:** one per handler and method, never grouped.
  Entry points that reach outside input: HTTP routes and API handlers, server
  actions, RPC and GraphQL resolvers, webhooks, scheduled jobs and queue
  consumers, websocket handlers, uploads, admin actions, model tools, and the
  data stores the browser reaches directly (kind `client_db_access`: tables,
  views, functions, storage buckets).
- For each row: registration and handler `path:line` from the search hits,
  the router `mount`, and `exposure` (`public`, `authenticated`, `internal`)
  from what the product intends, with evidence. Public by design is the most
  common reason for false findings: say so explicitly. Each model tool is its
  own `llm_tool` row.
- **Role model:** from policies, grants, function privileges, storage policies
  and role helpers, one line per table or resource with the minimum role per
  operation, plus the list of privileged clients (service keys, admin
  clients, application database connections). Build it before S4.
- **Accounting:** every inventoried item ends as a reviewed row, a row not
  reviewed with its reason, or a low-confidence row "not reached". Items left
  out of the inventory go in `coverage.not_reviewed` with their reason.

### S4 Access control per entry point
For each entry point, answer the questions in `authz-matrix.md` and fill one
row: authentication, then authorization at function level, object level,
field level and tenant level. Every cell gets a status (`enforced`,
`missing`, `conditional`, `unknown`, `not_applicable`) and evidence.
- Find the guard that actually runs on this path: middleware with its
  matcher, decorators, router dependencies, wrapper functions, data access
  helpers, database policies. A guard counts only if you can show it covers
  this exact path and method.
- A check in a page, layout or client component does not protect a server
  action, an API route or a database table.
- When the check lives in a helper you have not read, read it. If you cannot,
  the cell is `unknown`, not `enforced`.
- **Privileged handlers** (service key, admin client, application database
  connection): compare the handler's own role and ownership checks with the
  role model (`authz-matrix.md`, section 7). A check weaker than the bypassed
  policy is `missing`, and a candidate.
- **Order of review:** shared guards first (auth helpers, middleware,
  privileged client constructors: read each once and give it a `G-` id with
  what it covers), then handlers that write, delete, move money, handle
  files, call a model, act as admin, use a privileged client or take an
  object id from the request, then reads of non-public data, then the rest.
- Read each handler file once, whole (or the handler function and its helpers
  in files over about 400 lines), and write its row right away.
- Bounded: after about 60 handler files read, leave the remaining rows
  "not reached" (`unknown` cells, low confidence) and move on to
  verification. A complete map with coverage gaps is worth more than a deeper
  review that never reaches its report.

### S5 Input to sink tracing
Two directions, per sink class in `sinks.md`:
- **Backward:** search the sink patterns, then follow each call's arguments
  back to an entry point's input.
- **Forward:** from each high-risk entry point (writes, admin, files, outbound
  requests, model calls), follow request fields to the sinks they reach.
- Record for each flow: source, the steps between, the control
  (parameterised query, encoding, allowlist, ownership check) and whether
  that control fits the sink. A control that fits another sink does not count
  (HTML escaping does not protect SQL).
- A sink entry cites the line of the call itself, in a file read in this run.
  A flow that leaves the handler for a helper or engine you have not opened
  is `unknown`, not `ok`: open the helper, following each request field to
  the call that uses it, including values stored by one request and used
  later by a job or engine.

### S6 AI boundaries
For every language-model call or agent loop, answer `ai-boundaries.md`:
untrusted content in the prompt, secrets and other users' data in context,
tools and their credentials, where the output goes, limits.

### S7 Design and configuration pass
- Per trust boundary (browser to server, server to database, server to third
  parties, model to tools), ask the STRIDE questions in one line each: can
  someone pretend to be another principal; change data they should not; deny
  having done something; read data they should not; exhaust a resource; gain
  a role they should not have.
- Run the checklist in `failure-modes.md` item by item. Record each item as
  checked with no issue, a candidate, or not applicable.

### S8 Verification
- Every candidate goes through `verification.md`: a reviewer's evidence is
  discovery, not verification. Group first: one verification per missing
  control, with the list of entry points that share it.
- Run the checklist yourself, as a separate pass after discovery: re-read the
  code from the registration, argue for the code being safe, and only keep
  what survives.
- Every `critical` or `high` finding gets this pass; record `verified_by`.
- Apply the finding gate and the rejection tests in `verification.md` before
  anything becomes a finding. Group entry points that share one missing
  control into one finding with a list of entry points.
- Candidates that survive become findings; a gap the code shows whose reach
  depends on something outside the repository becomes
  `needs_deployment_check` (at most `medium`) plus an open question; an item
  whose only condition is that a variable, secret or setting may be unset,
  weak or misconfigured becomes an open question only; partly covered ones
  become `conditional`; disproved ones become `rejected` with the reason.

### S9 Report
Write `reports/<area>.md` per `assets/report-template.md`: findings with
evidence and verification status, coverage (what was reviewed, what was not
and why), open questions only the user can answer, and the not-run list. Keep
the final message to the orchestrator short (paths, counts by severity,
not-run list).

## A change: D0 to D6

### D0 Baseline
- Identify the change: a branch against its base (`git merge-base HEAD
  <base>`), staged changes (`git diff --cached`), uncommitted changes
  (`git diff`), a commit range, or a patch the user pasted.
- If a previous scan of this repository exists, use it. Otherwise run S1 to
  S3 only for the components the change touches (the changed files, their
  routers and the files that import them).
- A scope in the request limits which changed files you review; a large
  change follows the D1 ranking, and the hunks not reviewed go to
  `coverage.not_reviewed`.

### D1 Risk triage
List changed files (`git diff --name-status <base>...HEAD` or the staged
equivalent) and rank the hunks:
1. route registrations, middleware, guards, decorators, auth helpers, session
   handling;
2. data access, migrations, database policies and grants, storage rules;
3. secrets, environment variables and their names (`NEXT_PUBLIC_`, `VITE_`),
   config files;
4. language-model calls, prompts, tools;
5. outbound requests, file handling, shell, raw queries;
6. other business logic; then UI, tests and docs.
A refactor of security code counts as risky until shown otherwise. Deleted
tests about authorization are a signal.

### D2 Surface delta
List entry points added, removed or changed; guards added, weakened, moved or
removed; new sinks; new principals or roles; database policies created,
dropped or relaxed.

### D3 Re-run S4 to S6 on the changed paths
Read whole changed functions, not only the hunks, plus their callers and
callees (blast radius). Fill authorization rows for changed and new entry
points. For a changed handler that uses a privileged client, or a changed
policy, grant or function, write the role model lines of the tables it
touches and compare (`authz-matrix.md`, section 7): a dropped or weakened
role check, a policy relaxed, or a function newly executable by API roles is
a candidate.

### D4 Propagation and regression checks
- Does a new route skip a guard its sibling routes use?
- Was a new guard applied only to the new code and not to older routes that
  need it?
- Did the change add a `TODO` near auth, a bypass or debug path, a hard-coded
  user, a relaxed CORS or database policy, or remove validation, maybe to fix
  an error?
- Did it move a check from the server to the client, or from the handler to
  middleware only?
- Did it switch a query from the caller's client to a privileged one, or add
  a `security definer` function without revoking execution from API roles?
- Run the `failure-modes.md` items the changed files can affect, and always
  V6, V7, V10, V11, V23 and V24 — the usual side effects of quick fixes.

### D5 Verification and causality
Run S8. Classify each finding as `introduced` (the change creates it),
`worsened` (it existed and the change makes it reachable or broader) or
`pre_existing` (noticed while reviewing, unchanged). Keep pre-existing ones;
the report lists them apart.

### D6 Report
Apply the budget and line-check rules above first. Same records and report
rules as S9, with `mode: change`: fill `in_change`/`introduced_by` with the
hunk (`path@@line`), and include the rows of the changed entry points only.
