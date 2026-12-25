# Authorization matrix (step S4 / D3)

Answer these questions for each entry point, in order. Each answer fills one
cell of the entry point's row. Cite `path:line` for every answer; when you
cannot, the cell is `unknown`.

IDs: ASVS 5.0.0 requirement numbers, CWE, OWASP API Security Top 10 2023.
Adapted from Mistral Vibe's `vibe-security` plugin review method (via the
open-source port `norandom/opencode-potato`, Apache 2.0).

## 1. Authentication (`authn`)
- Which principals can reach this path at all? Is it meant to be public? Look
  for intent in names and routes, but confirm with the code; a route under
  `/api/admin` is not protected by its name.
- Where is the caller's identity established, and is it verified on the server
  for this request (a session lookup, a verified token), not read from a
  client-controlled value (a header, a cookie flag, a body field,
  `localStorage`)?
- Does the guard run before any side effect, on every method the handler
  accepts?
- An entry point with `exposure: public` gets `authn: not_applicable`, even
  when the handler reads an optional session to personalise the response; say
  so in `mechanism`. Only ask then whether the response leaks non-public data.
- Gaps to look for: missing check (CWE-306), identity taken from the client
  (CWE-602, CWE-603), debug or alternate login paths (CWE-288).

## 2. Function-level authorization (`function_level`)
- Does this function need a role (admin, owner, staff, billing manager)? Where
  is the role read, and is it read from server-side data rather than from the
  request?
- Is the same role check applied to the backing action, not only to the page
  or button that shows it?
- Gaps: missing check (CWE-862), check in the wrong place (CWE-863, CWE-285).
  OWASP API5:2023.

## 3. Object-level authorization (`object_level`)
- Does the handler take an identifier from the request (path parameter, query,
  body, form field, hidden input)?
- Before reading or changing the record, does the code check that it belongs
  to the caller (owner id equals the session user, membership in a team that
  owns it), or does the query filter by the caller's id?
- For child records (a comment of a post, an item of an order), is the child
  bound to a parent the caller owns?
- Does a database policy (RLS) enforce it instead? Then cite the policy and
  confirm the query runs as the user, not with a service key.
- Gaps: CWE-639, CWE-862. OWASP API1:2023.

## 4. Field-level authorization (`field_level`)
- On create and update: does the handler copy the whole request body or form
  into the write (spread, `Object.assign`, `**data`, `update(req.body)`)? Can
  the caller set `role`, `is_admin`, `owner_id`, `user_id`, `tenant_id`,
  `price`, `status`, `verified`?
- On read: does the response include fields this caller should not see
  (password hashes, tokens, other users' emails, internal notes)?
- Gaps: CWE-915 (mass assignment), CWE-200, CWE-213. OWASP API3:2023.

## 5. Tenant isolation (`tenant`)
- Is the app multi-tenant (organisations, workspaces, teams)? If not,
  `not_applicable`.
- Is every query scoped to the caller's tenant, from server-side membership,
  not from a tenant id in the request?
- Gaps: CWE-639, CWE-566.

## 6. Special kinds of entry point
- **Database tables, views and RPC functions the browser reaches directly
  (`client_db_access`, e.g. Supabase/Postgres RLS).** Read grants and RLS
  policies together.
  - `authn`: `enforced` when every policy (and grant) for the operation
    targets `authenticated` or a narrower role and none targets `anon` or
    `public`; `missing` when RLS is off and `anon` keeps its default grants,
    or a policy is granted to `anon` on non-public data.
  - `function_level`: which operations (select, insert, update, delete) exist
    for which role; an operation with RLS on and no policy is denied, so it
    counts as `enforced` for that operation.
  - `object_level`: the `using` clause compares the owner column to
    `auth.uid()` (or checks membership through a join); `using (true)` is
    `missing` on private data.
  - `field_level`: update policies need `with check`, and columns such as
    `role` or `owner_id` must not be writable by the row's owner (column
    grants or a trigger).
  - `tenant`: policies check membership in the row's organisation.
  - Views without `security_invoker = true` and `security definer` functions
    skip RLS: rate them from their own `where` clauses and grants.
  - Functions: `authn` from who may execute them (new functions are executable
    by `PUBLIC`, and on Supabase by `anon` and `authenticated` through default
    privileges, unless revoked); `function_level` and `object_level` from the
    checks inside the function.
  - Storage buckets: `select` policies on `storage.objects` govern listing and
    reading through the API even for a public bucket; one without a role
    (`to authenticated`) and without a tenant or owner path predicate lets
    every caller list every object.
  - What is not in the repo (dashboard-side settings) is `unknown` with an
    open question, never `enforced`.
- **Webhooks.** The sender is a service, not a user. A verified signature
  (computed over the raw body with the endpoint secret, checked before any
  side effect) counts as `authn: enforced`; no verification is
  `authn: missing` (CWE-345, CWE-347). `function_level` asks whether the event
  type is checked; `object_level` asks whether the records the event names are
  looked up from the verified payload and not from query parameters or
  unverified fields.
- **Scheduled jobs and queue consumers.** `exposure: internal`. If the job is
  triggered through an HTTP route (cron hooks, cloud schedulers), that route
  is the entry point: it needs a secret or platform header check (`authn`).
- **LLM tools (`llm_tool`).** Authentication is usually inherited from the
  chat endpoint that runs the model. Authorization must be bound to the
  requesting user inside the tool: a tool that takes any id or email and
  queries with application credentials is `object_level: missing`.

## 7. Privileged data access (service key, admin client, application database connection)
The usual gap in AI-built apps: a server route checks that the caller is
signed in, or a member, then reads or writes through a client that skips the
database's policies. The handler's own checks are then the only authorization,
and they must be as strict as what the system requires.
- Mark the entry point `privileged` when its handler (or a helper it calls)
  queries through a privileged client from the role model.
- Take the **required role** for each table and operation it touches from the
  role model: the policy the client bypasses, else the check sibling routes
  use for the same resource and operation.
- `function_level` is `enforced` only when the handler reads the caller's role
  from server-side data and that role is at least the required one. A
  membership check, a sign-in check, or a role weaker than the bypassed policy
  is `missing`, with evidence naming both lines: "members pass
  (route.ts:22); policy x_delete requires admin (014.sql:51)".
- **A read is not a write permission.** A lookup with the caller's own client
  that succeeds under a read policy proves the caller may read the row; it
  does not authorize a privileged write whose policy requires a higher role.
- **Every identifier is bound.** Each id from the request (path, query, body,
  nested arrays), not only the first, must be checked against the caller's
  tenant before the privileged query, or the query must filter by the tenant
  taken from server-side membership.
- **Side effects before the check.** If the handler calls a third-party API,
  sends a message, charges money or writes elsewhere before the step that a
  policy would deny, that policy does not protect the side effect: rate the
  cell from the checks that run before it.
- **Database functions** (`security definer`, or any function run by a
  privileged client) are rated like handlers: who may execute them (role
  model), then whether the function checks the caller itself.
- A `missing` cell here is a finding candidate (CWE-862 for a missing role
  check, CWE-863 for a check weaker than the policy, CWE-639 for an unbound
  id; checklist V8, V24 or V25), never only a note.

## 8. Inherited guards
For every guard you rely on, prove it covers this exact path:
- Middleware: read its matcher or path list and the order it is registered in.
  A matcher that excludes `/api`, a regex that misses a trailing segment, or
  registration after the route means no coverage.
- Router-level dependencies or decorators: confirm the route is registered on
  that router, and that the router is mounted with them.
- Database policies: confirm the table has RLS enabled, that a policy exists
  for this operation (select, insert, update, delete) and role, and that the
  query runs with the user's token.
- Framework note (e.g. Next.js): a check in a layout or page does not cover
  server actions or route handlers in the same folder.
- Middleware as the only check is `conditional` at best (CWE-863): keep a
  check close to the data.

## Recording
- A cell is rated from code read in this run; a handler nobody opened gets
  `unknown` cells and low confidence.
- A cell compares what the code enforces with what the system requires. When
  the product intends the access (the role model or the product's own rules
  allow it), the cell is `enforced` with that reason, not `conditional`.
- Every `missing` or `conditional` cell on a path that reads or writes
  non-public data is a finding candidate and must end as a finding, a rejected
  candidate with its reason, or a low-confidence entry in `candidates`. One
  finding per missing control. Severity follows `verification.md`.
- Public by design (a marketing page, a public catalogue) is a valid answer:
  record why you believe it, and do not raise a finding.
