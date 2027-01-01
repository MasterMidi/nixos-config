# Stage 01 — Plan

One job: produce a short, approved implementation plan.

## Inputs
- Working (this run): `../00-brainstorm/concepts_brief.md` (must be approved)
- Reference (every run): the repo root `AGENTS.md` (routing table, critical
  rules) — see the workspace `AGENTS.md` for the repo root path
- Reference (every run): the area README and inventory data named by the
  repo routing table for this task type
- Reference (every run): the specific files this task will touch

Do NOT load: other stages' outputs, unrelated host configs, the whole
`inventory/` tree — only what the routing table names for this task type.

## Process
1. If `../00-brainstorm/concepts_brief.md` is missing or not approved, stop
   and say which.
2. For large changes (new service, multi-host, architectural), run
   `/egm-draft` → `/egm-review` → `/egm-resolve` on the design first; the
   plan distills the resolved design. For small changes, write the plan
   directly from the brief.
3. Produce a short implementation plan: files to change, modules/options
   to use (verify every name with the NixOS MCP server, channel
   "unstable"), risks, and how stage 03 will verify the result.
4. Record open decisions as explicit options for the human, not as
   decisions already made.

## Outputs
- `output.md` — the plan.
  First line after the title: `Status: draft — awaiting human approval`.

## Check
A person reads `output.md` and approves or rejects it.
On approval, set `Status: approved`.
On rejection, set `Status: blocked — <reason>` and stop.
