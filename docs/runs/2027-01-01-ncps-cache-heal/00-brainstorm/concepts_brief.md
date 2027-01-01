# Stage 00 — Concepts brief (skipped)

Status: approved — direction chosen interactively with the human on
2027-01-01, confirmed with the stage-01 plan approval

## Skip note

Stage 00 (EGM brainstorm) is skipped for this run. The direction was already
chosen interactively with the human on 2027-01-01: after a read-only
investigation of the failed `dply .#aether` deploy, the human selected the
options "Harden fallback=true" and "Heal andromeda ncps" from the presented
remediation menu. This file records that decision so stage 01 has an
approved-direction input to work from.

## Problem statement (as investigated)

The deploy of aether from meridian failed while building the system profile:
nix could not fetch two store paths (`unit-podman-prune.service`,
`unit-qemu-guest-agent.service`) from the only substituter
(`http://127.0.0.1:8642`, ncro on meridian) and — because
`fallback = false` (Determinate Nix default, not set in any config file) —
aborted instead of building the two trivial, locally-present derivations.

Root cause (evidence gathered 2027-01-01, all read-only):

1. ncro races the fleet cache ncps on andromeda:8501 first. andromeda
   returns narinfo 200 but the NAR fetch fails.
2. The NAR files exist and the ncps sqlite DB is consistent — but 347 NAR
   files under `/mnt/longhorn/ncps/store/nar/` are owned `root:root` mode
   `400`, created 2026-12-29 11:49 (one minute before the ncps restart that
   disabled CDC). The chunk→nar migration was run as root; the ncps service
   (user `ncps`) gets EACCES on all 347. All 347 are linked to narinfos —
   every one is an active landmine. First "permission denied" errors in the
   ncps journal: 2026-12-29 23:15.
3. ncro converts the upstream 500 into 502 "upstream unavailable"; nix
   retries, disables the cache, and with `fallback = false` hard-fails the
   build.
4. Aggravating rot: 52,163 orphaned chunk files (1.9 G) and 267 orphaned
   whole NARs remain in storage (DB records purged 2026-12-29, files left
   behind); `ncps fsck` with CDC disabled does not see the chunk orphans.

## Chosen direction (human, 2027-01-01)

- Heal andromeda: fix ownership of the 347 root-owned NAR files so the
  fleet cache serves them again.
- Harden the repo: `nix.settings.fallback = true` in
  `dendritic-modules/nix.nix` so cache errors degrade to local builds
  instead of hard-failing deploys fleet-wide.
- Cleanup of orphaned files and prevention measures: open decisions,
  recorded in `01-plan/output.md`.
