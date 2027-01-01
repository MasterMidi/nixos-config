# Stage 02 — Implement

One job: apply the approved plan in the main checkout.

## Inputs
- Working (this run): `../01-plan/output.md` (must be approved)
- Reference (every run): the repo root `AGENTS.md` (critical rules: nixfmt,
  tabs, jj not git, secrets via SOPS) — see the workspace `AGENTS.md` for
  the repo root path
- Reference (every run): the files the plan says it will change

Do NOT load: other stages' outputs beyond the plan, unrelated hosts.

## Process
1. If `../01-plan/output.md` is missing or not approved, stop and say which.
2. Apply the plan. Follow repo critical rules: `pkgs.nixfmt` only, tabs
   (size 2), existing codebase patterns.
3. Snapshot and dry-build: run `jj st` first (jj snapshots the working
   copy on every command, which is what tracks new files; flakes only see
   git-tracked files), then `nixos-rebuild dry-build --flake .#<hostname>`
   for each affected host. Fix what it reports.
4. Never `git add` — jj owns the working copy in this colocated repo.
5. Never switch or deploy from this stage.

## Outputs
- `output.md` — what changed, dry-build result per host.
  First line after the title: `Status: draft — awaiting human review`.

## Check
A person reviews the diff (`jj diff`) and the dry-build results.
On approval, set `Status: approved`.
On rejection, set `Status: blocked — <reason>` and stop.
