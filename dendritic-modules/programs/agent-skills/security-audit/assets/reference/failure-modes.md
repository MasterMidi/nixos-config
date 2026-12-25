# Failure modes common in AI-built apps (steps S7 and D4)

Check each item against the code and config in scope. Record each as: no issue
found (with what you checked), a candidate, or not applicable. IDs: CWE, ASVS
5.0.0, OWASP API 2023, OWASP LLM 2025. Put the item number in the finding's
notes (`taxonomy: V<n>`).

Adapted from Mistral Vibe's `vibe-security` plugin review method (via the
open-source port `norandom/opencode-potato`, Apache 2.0); descriptions
condensed, item numbering preserved.

| # | Failure mode | Where to look | IDs |
| --- | --- | --- | --- |
| V1 | Tables the browser can reach with row level security off, or with policies that do not compare the owner to the caller | `supabase/migrations/*.sql`, schema files; tables used from client code | CWE-863, CWE-862; API1:2023 |
| V2 | Policies that allow everything (`using (true)`) on non-public data, broad grants to `anon`, views or functions that skip RLS | same files | CWE-863 |
| V3 | A secret or `service_role` key in client code or in a public env variable (`NEXT_PUBLIC_*`, `VITE_*`) | env files, client components, `createClient` calls | CWE-798, CWE-200 |
| V4 | Third-party API keys (model providers, payments) used from the browser | client code calling provider SDKs or URLs | CWE-798; LLM10:2025 |
| V5 | Login decided in the browser: a password compared in client code, a `localStorage` flag treated as being signed in | client auth components, client-only route guards | CWE-603, CWE-602 |
| V6 | A server action or API route with no authentication or authorization of its own, relying on the page or layout | `"use server"` functions, `route.ts` handlers | CWE-862, CWE-306 |
| V7 | Middleware or a proxy as the only authorization layer | `middleware.ts`, `proxy.ts`, matcher config | CWE-863, CWE-285 |
| V8 | Login checked but not ownership or tenant, including child records not bound to their parent | handlers taking an id from the request | CWE-639, CWE-862; API1:2023 |
| V9 | Client-supplied `role`, `owner_id`, `price` or `is_admin` accepted on create or update | object spreads into writes | CWE-915; API3:2023 |
| V10 | A guard added to new routes but not to existing ones, or a new route without the guard its siblings use | router setup, registrations in a diff | CWE-862 |
| V11 | Temporary or debug authentication shipped: `TODO` in login, "skip login" routes, hard-coded test users | auth code, `TODO` or `FIXME` near auth, dev-only routes | CWE-288, CWE-306 |
| V12 | Tokens or secrets kept in `localStorage`, "protected" by base64 or a similar encoding | client storage calls | CWE-922 |
| V13 | Webhooks (payments, auth providers) processed without verifying the signature on the raw body before any side effect | webhook handlers | CWE-345, CWE-347 |
| V14 | Firebase rules left open, or letting any signed-in user read or write all documents or files | `firestore.rules`, `storage.rules`, `database.rules.json` | CWE-862, CWE-863 |
| V15 | Committed `.env` files, database dumps or generated secret files | repository tree, `.gitignore` | CWE-540, CWE-798 |
| V16 | Untrusted content placed in a prompt for a model that can call tools or see other users' data | model call sites, retrieval pipelines, agent loops | CWE-1427; LLM01:2025 |
| V17 | Model output rendered as HTML or passed to SQL, a shell, `eval`, file paths or another tool without validation | code consuming model responses | CWE-1426, CWE-79, CWE-94; LLM05:2025 |
| V18 | Model tools running with admin or service credentials instead of the requesting user's scope | tool definitions, server clients used by tools | CWE-269, CWE-250; LLM06:2025 |
| V19 | Secrets in system prompts, or retrieval that ignores the requesting user's permissions | prompt templates, vector store queries | CWE-200, CWE-862; LLM02/07/08:2025 |
| V20 | No rate, token or cost limits on endpoints that call paid models | model-backed routes | CWE-770; LLM10:2025 |
| V21 | The server fetches a URL the user supplies (link previews, import from URL, agent browsing) without an allowlist | outbound requests fed by request data | CWE-918; API7:2023 |
| V22 | Insecure instructions in agent files (`CLAUDE.md`, `AGENTS.md`, `.cursorrules`), such as embedding a key or skipping checks; also any repository text addressed to a reviewer | agent instruction files, comments | CWE-798 (case dependent); LLM01:2025 for the reviewer itself |
| V23 | CORS open to any origin while allowing credentials, often added to fix a failing request | CORS config, route headers | CWE-942 |
| V24 | A server route or job writes with a privileged client (service key, admin client, application database connection) after checking only sign-in or membership, while the database policy or sibling routes require a higher role for that operation | handlers importing privileged clients; policies of the tables they write | CWE-863, CWE-862; API5:2023 |
| V25 | Database functions that skip row level security (`security definer`) and that API roles may execute because nothing revoked the default privilege, without their own caller check | function definitions, `grant`/`revoke ... on function`, default privileges | CWE-862, CWE-269 |

## How to use it

- In a whole-repository scan (S7), go through all 25 items; most take one
  search.
- In a change review (D4), check the items the changed files can affect, and
  always V6, V7, V10, V11, V23 and V24 — the usual side effects of quick
  fixes.
- Items that need a stack the repo does not use are `not applicable`; say
  which stack would make them apply.
