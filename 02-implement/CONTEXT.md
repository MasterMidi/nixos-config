# Stage 02 — Implement

## Read first

- ../01-plan/output.md (the approved plan)
- (the files the plan says it will change)

## Do

Apply the approved plan in the main checkout. Follow the repo AGENTS.md
critical rules: nixfmt, existing patterns. After editing, run
`git add -A && nixos-rebuild dry-build --flake .#<hostname>` and fix what
it reports. Never switch or deploy from this stage.

## Write to

output.md (what changed, dry-build result)

## Stop

Wait for human review of the diff before stage 03 runs.
