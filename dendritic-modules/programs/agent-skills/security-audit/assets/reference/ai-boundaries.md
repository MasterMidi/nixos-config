# AI boundaries (step S6)

For every place the code calls a language model or runs an agent loop, fill
the `llm` record of the entry point that triggers it (usually a chat or
summarise route). Adapted from Mistral Vibe's `vibe-security` plugin review
method (via the open-source port `norandom/opencode-potato`, Apache 2.0).

| Field | Question |
| --- | --- |
| `call_at` | Where the call is made (`path:line`). |
| `untrusted_in_prompt` | Text in the prompt that someone other than the developer controls, and where it goes in: user messages (in the system prompt or as a user turn), uploaded or retrieved documents, web pages, emails, tool results, database rows written by users. Cite `path:line`. |
| `data_in_context` | What else is in the context: system prompt contents, secrets or keys, other users' data, internal records, tool results. |
| `tools` | Names of the tools or functions the model can call. |
| `tool_credentials` | With whose rights the tools run: the requesting user's session or scope, a service key, an admin token, the application's database connection. |
| `output_to` | Where the output goes: a JSON or text reply, HTML or Markdown rendering, a database write, SQL, a shell, a file path, a URL fetch, another tool, another model. |
| `limits` | Rate, token, cost and loop limits; who pays. |
| `status` | `ok`, `missing`, `conditional` or `unknown` for the boundary as a whole. |

**Each tool is also its own entry point** of kind `llm_tool` (trigger =
the tool call, registration = the tool's schema or decorator, handler = its
implementation, `path:line`). The model can call it with arguments shaped by
untrusted text, so fill its authorization row like any route: the arguments
are its inputs, and authorization must bind them to the requesting user
(`authz-matrix.md`, section 6).

## Checks

1. **Untrusted content next to power.** Untrusted text in a prompt for a model
   that can call tools or sees other users' data: is there a separation (tools
   limited to the requesting user's scope, confirmation before side effects,
   no secrets in context)? CWE-1427; LLM01:2025. Checklist V16.
2. **Output used as code or markup.** Model output rendered as raw HTML, or
   passed to SQL, a shell, `eval`, a file path, a URL or another tool without
   the control that sink needs (`sinks.md`). CWE-1426, CWE-79, CWE-94;
   LLM05:2025. Checklist V17.
3. **Tool credentials.** Tools running with a service or admin key instead of
   the requesting user's rights; tools that write without the caller's
   authorization check. CWE-269, CWE-250; LLM06:2025. Checklist V18.
4. **Secrets and other users' data in context.** API keys or internal URLs in
   system prompts; retrieval (vector search, database lookups) not filtered by
   the requesting user's permissions. CWE-200, CWE-862; LLM02/LLM07/LLM08:2025.
   Checklist V19.
5. **Cost and abuse limits.** Endpoints that call paid models without
   authentication, rate limits, token caps or loop limits; provider keys in the
   browser. CWE-770; LLM10:2025. Checklists V4, V20.

Phrase findings as the missing control ("the summariser's tools run with the
service key, not the caller's session") and the fix. Do not write example
injection prompts (hard rule 3: defensive only).
