# Stage 00 — Brainstorm

One job: turn the raw concept into a reviewed concepts brief.

## Inputs
- Working (this run): the raw concept or problem statement from the human
- Reference (every run): the repo root `AGENTS.md` (routing table) — see
  the workspace `AGENTS.md` for the repo root path

Do NOT load: other stages' outputs, the whole repo.

## Process
1. If the concept is missing, stop and ask for it.
2. Run the EGM brainstorm skill (`/egm-brainstorm`): drill the problem
   statement with open-ended questions, pass the readiness gate, run the
   parallel Goldfish review, and iterate on objections until the concept
   survives scrutiny. Do not start implementation work in this stage.
3. Trivial fixes may skip this stage — note the skip in `concepts_brief.md`.

## Outputs
- `concepts_brief.md` — produced by the skill; keep it in this folder.
  First line after the title: `Status: draft — awaiting human approval`.

## Check
A person reads `concepts_brief.md` and approves or rejects it.
On approval, set the status line to `Status: approved`.
On rejection, set `Status: blocked — <reason>` and stop the run here.
