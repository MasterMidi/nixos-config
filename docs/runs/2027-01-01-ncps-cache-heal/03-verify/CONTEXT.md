# Stage 03 — Verify

One job: check the change against the plan and propose write-back.

## Inputs
- Working (this run): `../02-implement/output.md`
- Working (this run): the diff under review (`jj diff`)
- Reference (every run): `../01-plan/output.md` (what was planned)

Do NOT load: the brainstorm brief, unrelated stages' outputs.

## Process
1. If `../02-implement/output.md` is missing, stop and say which.
2. Check the diff against the plan: correctness, naming conventions,
   inventory consistency, no secrets in plaintext.
3. List anything the human should test manually (e.g.
   `sudo nixos-rebuild switch`, service health).
4. Propose the write-back: repo facts for AGENTS.md or `docs/decisions/`,
   and any cross-project lessons for global memory.

## Outputs
- `output.md` — verdict, checks completed, activation findings,
  write-back proposals.
  First line after the title: `Status: draft — awaiting human decision`.

## Check
A person reads the verdict and decides on deployment and cleanup.
Deployment and cleanup are human decisions, never agent-initiated.
Set `Status: approved` / `Status: blocked — <reason>` /
`Status: abandoned — <reason>`.
