# Stage 03 — Verify

Status: draft — awaiting human decision

## Verdict

The diff matches the approved plan (01-plan/output.md): one additive
`fallback = true` in `nix.settings` with an explanatory comment, nothing
else. Naming follows the file's existing `nix.settings` pattern; no
inventory data touched; no secrets or private IPs in the diff or stage
artifacts. Part B (andromeda heal) was executed and verified per the
approved commands. Ready for the human's deployment decision.

## Checks completed

- nixfmt 1.5.0 `--check` on `dendritic-modules/nix.nix`: clean.
- Option verified via NixOS MCP (unstable) before use: no declared
  `nix.settings.fallback`, but `nix.settings` is an open submodule passing
  arbitrary nix.conf keys through (same pattern as `keep-outputs`,
  `warn-dirty` in the same file); `fallback` confirmed a live key
  (`nix config show fallback` → `false` on meridian).
- Dry-builds from the workspace (after `jj st`): meridian, aether,
  andromeda, zenith, hyperion — all rc=0, 0 errors.
- voyager/callisto (aarch64) fail to evaluate — **pre-existing**, proven by
  control dry-builds from the main checkout without this change (identical
  rc=1). Not caused by this diff; flagged separately for the human.
- Part B verification: 0 non-ncps-owned files remain in the andromeda
  store; both previously-failing NARs serve 200 directly and via ncro;
  fsck shows only the 267 known orphans.

## Activation findings (operational notes for when you deploy)

- Not yet activated anywhere — no switch/deploy has been run.
- Observed during Part B: after fixing cache-side file permissions, ncro
  kept returning 502 for ~2 minutes (upstream cooldown / cached failure)
  before re-probing and recovering on its own. Expect the same brief
  window after any future cache-side repair; don't panic-retry deploys
  during it.
- After activating on a host, verify with `nix config show fallback`
  (expect `true`).

## Manual tests for the human

1. Re-run `dply .#aether` — should now complete (cache healed; does not
   depend on the repo change).
2. After committing the diff: activate on meridian first
   (`sudo nixos-rebuild switch --flake .#meridian` from the main checkout
   once the change is committed there, or via your usual flow), then
   `nix config show fallback` → `true`; then the other hosts per your
   normal rollout.
3. Watch `journalctl -u ncps` on andromeda for absence of
   `"permission denied"` and `journalctl -u ncro` on meridian for 502s.
4. voyager/callisto: fix the pre-existing eval failures separately, then
   dry-build on-host before any rollout to them.

## Write-back proposals (for when this ships)

Repo (this repo only):

1. `docs/decisions/2027-01-ncps-root-owned-nars.md` — incident record:
   root-run chunk-to-nar migration on andromeda 2026-12-29 11:49 created
   347 root:root 0400 NARs; ncps (user ncps) EACCES since 23:15 that day;
   ncro 502 → nix hard-fail (fallback=false) → aether deploy failure
   2027-01-01 16:01; fix = chown + `fallback = true`; prevention below.
2. Comment in `hosts/andromeda/ncps.nix`: manual ncps maintenance commands
   (`migrate-chunks-to-nar`, `fsck --repair`, …) must run as
   `sudo -u ncps`, never root — root-run maintenance caused this outage.
   (Part C3, open decision.)
3. Optional: weekly `ncps fsck` timer on andromeda + alert on
   `"permission denied"` in the ncps journal, so cache rot is detected
   rather than masked by `fallback = true`. (Part C4, open decision.)
4. Orphan cleanup (52,163 chunk files / 1.9 G + 267 whole NARs) in the
   nightly maintenance window. (Part C1/C2, open decision.)

Global memory (cross-project lessons — to write via the agent-memory
skill after ship, one file per topic + index line):

5. "Never run stateful-service maintenance as root when the service runs
   as a dedicated user": files created root-owned become unreadable to the
   service (EACCES) and cause partial, hard-to-diagnose outages; always
   `sudo -u <service-user>`, then probe-read to verify.
6. "Nix hard-fails builds on substituter 5xx unless fallback=true": fleets
   fronted by a custom cache proxy should set `nix.settings.fallback =
   true` so cache rot degrades to local builds instead of aborting deploys.

## Open decisions remaining with the human

- Commit message + commit of `dendritic-modules/nix.nix` (stage artifacts
  in the workspace working copy are not part of the intended commit).
- Deployment order and hosts.
- Part C1–C4 above.
- Where to park the pre-existing voyager/callisto eval failures.
- Workspace cleanup after ship: `jj workspace forget nixos-cache-heal`
  (verify target with `jj workspace list` first, per repo AGENTS.md).
