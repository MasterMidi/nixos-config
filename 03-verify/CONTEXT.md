# Stage 03 — Verify

## Read first

- ../02-implement/output.md
- the diff under review

## Do

Check the change against the plan: correctness, naming conventions,
inventory consistency, no secrets in plaintext. List anything the human
should test manually (e.g. `sudo nixos-rebuild switch`, service health).
Propose the write-back: repo facts for AGENTS.md or decisions/, and any
cross-project lessons for global memory.

## Write to

output.md

## Stop

Present the summary and wait. Deployment and cleanup are human decisions.
