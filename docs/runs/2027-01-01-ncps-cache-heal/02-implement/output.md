# Stage 02 — Implement: results

Status: approved — human reviewed the diff 2027-01-01 ("Diff OK — stage 03")

## Part B — andromeda heal (executed 2027-01-01, per plan approval)

- B1: `sudo find /mnt/longhorn/ncps/store -type f ! -user ncps -exec chown ncps:ncps {} +`
  → 347 files fixed, **0 non-ncps-owned files remain** in the store.
- B2: both previously-failing NARs serve **200** directly on andromeda:8501
  (sizes 1416/1408, matching their narinfo NarSize).
- B3: end-to-end via ncro from meridian — both serve **200**
  (`nar attempt won`, route direct). Note: immediately after the chown ncro
  still returned 502 for ~2 minutes (upstream cooldown / cached failure);
  it re-probed and recovered on its own.
- B4: read-only `ncps fsck` re-run → only the 267 known orphaned whole NARs
  remain (Part C open decision); no permission-related issues.
- **The human can re-run `dply .#aether` now** — the cache serves the
  previously-failing paths; the repo change is not required for that.

## Part A — repo change (applied in workspace, not committed)

File: `dendritic-modules/nix.nix` — added `fallback = true;` to
`nix.settings` with an explanatory comment (full diff below / `jj diff`
in the workspace). nixfmt 1.5.0 `--check`: clean.

## Dry-build results (from the workspace, `jj st` first)

| Host | System | Result |
|---|---|---|
| meridian | x86_64 | rc=0, 0 errors (47 s, 7 derivations) |
| aether | x86_64 | rc=0, 0 errors |
| andromeda | x86_64 | rc=0, 0 errors |
| zenith | x86_64 | rc=0, 0 errors |
| hyperion | x86_64 | rc=0, 0 errors |
| voyager | aarch64 | rc=1 — **pre-existing**, control-verified |
| callisto | aarch64 | rc=1 — **pre-existing**, control-verified |

Pre-existing failures: dry-building voyager/callisto from the **main
checkout** (without this change) fails identically (rc=1). voyager hits an
option-merge conflict in
`dendritic-modules/services/openthread-border-router/openthread-border-router.nix`;
callisto fails during option-value merging. **These two hosts currently do
not evaluate at all** — unrelated to this task, flagged for the human to
park/fix separately. Their dry-builds still need to happen on-host once
that's fixed.

## Diff under review (`jj diff dendritic-modules/nix.nix`)

```diff
@@ -130,6 +130,13 @@
           # ncro must be the *only* substituter to be fully effective; it
           # proxies the upstreams configured in services.ncro below.
           substituters = lib.mkForce [ "http://${config.services.ncro.settings.server.listen}" ];
+          # Fall back to building from source when a substituter errors
+          # (5xx/network) instead of aborting the build. Determinate Nix
+          # defaults fallback=false, which turned 347 root-owned, unreadable
+          # NARs in the fleet cache (ncps on andromeda, created by the
+          # 2026-12-29 chunk-to-nar migration run as root) into hard deploy
+          # failures even when the .drv was local and trivial.
+          fallback = true;
           # derived from cacheUpstreams above; adding a public cache is a
```

The working copy also contains the stage artifacts (00-brainstorm/,
01-plan/, 02-implement/, 03-verify/ folders) — untracked additions, not
part of the intended commit.

## Next checkpoint

Human reviews the diff above. Deployment (`nixos-rebuild switch` /
`dply`) and commit are human decisions — stage 03 (verify) runs after the
human decides. Part C items (orphan cleanup, prevention comment,
monitoring, incident note) remain open decisions from the approved plan.
