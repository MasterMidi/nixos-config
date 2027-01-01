# Stage 01 — Plan: heal andromeda ncps + harden nix fallback

Status: approved — human approved 2027-01-01 ("Approve — I run B1");
Part B1 executed by the agent per that approval, Part A next

## Root cause (evidence, all gathered read-only on 2027-01-01)

Deploy of aether from meridian failed at 16:01 CET while building the system
profile. Chain:

1. meridian's only substituter is ncro (`127.0.0.1:8642`), which races the
   fleet cache ncps on `andromeda:8501` first.
2. andromeda's ncps serves narinfo 200 but the NAR fetch fails with
   `500 "permission denied"` — the NAR files exist and the sqlite DB is
   consistent, but **347 NAR files under `/mnt/longhorn/ncps/store/nar/`
   are owned `root:root` mode `400`**, created **2026-12-29 11:49** (one
   minute before the 11:50:42 ncps restart that disabled CDC). The
   chunk→nar migration was run as root; the ncps service runs as user
   `ncps` and gets EACCES on all 347. **All 347 are linked to narinfos** —
   every one is an active landmine. First "permission denied" in the ncps
   journal: 2026-12-29 23:15. The two paths your deploy needed
   (`harmh4g…-unit-podman-prune.service`, `i7mr5av…-unit-qemu-guest-agent.service`)
   are among them.
3. ncro converts the upstream 500 into `502 "upstream unavailable"`.
4. nix retries 5×, disables the cache for 60 s, and aborts — because
   `fallback = false` is the effective setting (Determinate Nix 3.26
   default; not present in `/etc/nix/nix.conf`, `nix.custom.conf` or
   `~/.config/nix/nix.conf`). Both `.drv` files were present locally and
   trivial (`preferLocalBuild`), so a local build was possible; the error
   message itself suggests `--fallback`.
5. Aggravating rot on andromeda: 52,163 orphaned chunk files (1.9 G) and
   267 orphaned whole NARs remain in storage (DB records purged 2026-12-29,
   files left behind). `ncps fsck` with CDC disabled reports only the 267
   whole-NAR orphans; the chunk orphans are invisible to it (DB `chunks`
   and `nar_file_chunks` tables are empty — verified).

## Part A — repo change: `fallback = true` (workspace `/etc/nixos-cache-heal`)

File: `dendritic-modules/nix.nix`, in the `nix.settings` attrset, directly
after the `substituters` line (~line 132). Option verified via NixOS MCP
(unstable): no declared `nix.settings.fallback` option, but `nix.settings`
is an open submodule that passes arbitrary nix.conf keys through (same
pattern as `keep-outputs`, `warn-dirty` already in this file), and
`fallback` is a live nix.conf key on this fleet (`nix config show fallback`
→ `false`).

Proposed diff (spaces, matching the file; `[*.nix] indent_style = space`
in `.editorconfig`):

```diff
           # ncro must be the *only* substituter to be fully effective; it
           # proxies the upstreams configured in services.ncro below.
           substituters = lib.mkForce [ "http://${config.services.ncro.settings.server.listen}" ];
+          # Fall back to building from source when a substituter errors
+          # (5xx/network) instead of aborting the build. Determinate Nix
+          # defaults fallback=false, which turned 347 root-owned, unreadable
+          # NARs in the fleet cache (ncps on andromeda, created by the
+          # 2026-12-29 chunk→nar migration run as root) into hard deploy
+          # failures even when the .drv was local and trivial. See
+          # docs/decisions/2027-01-ncps-root-owned-nars.md.
+          fallback = true;
```

Semantics: 404 narinfo already falls through to a local build; this only
changes behavior on cache *errors* (5xx/network), which is exactly the rot
case. Risk: it can mask cache rot (builds succeed silently while the cache
is broken) — mitigation is the monitoring open decision in Part C.

Affected hosts (import `self.nixosModules.nix` directly or via
`nix-interactive-machine`): aether, andromeda, callisto, voyager,
hyperion, meridian, zenith. Dry-build each at stage 02
(`jj st` first, then `nixos-rebuild dry-build --flake .#<host>`).

## Part B — heal andromeda (production host, exact commands for approval)

Run on andromeda. Ownership fix only — no chmod needed (mode 400 matches
the 1,111 healthy ncps-owned whole NARs; directories are already
`ncps:ncps`):

```bash
# B1. Fix ownership of the root-owned files (347, all under store/)
sudo find /mnt/longhorn/ncps/store -type f ! -user ncps -exec chown ncps:ncps {} +

# B2. Verify the two previously-failing NARs now serve (expect 200)
curl -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8501/nar/049gk6ym8m1abwp99gjynni9ifn3kcn5bvp3kmvzbgydxbpskrn2.nar
curl -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8501/nar/07ibx3ksrf0fs5r922aq9vd1db0icmipzfi7ixkr0yvhqdp2nmj3.nar

# B3. End-to-end via ncro from meridian (expect 200)
#     curl -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8642/nar/harmh4g6117dk069y9jgc80nqgm7h7sq.nar

# B4. Re-run read-only fsck — expect only the 267 orphaned whole NARs left
sudo -u ncps /nix/store/k71r3rwrcq35cna9wqxc7m3ir9wkazsf-ncps-0.10.1/bin/ncps \
  --config /nix/store/a2i5gvgc9rzjqp7fkqjywvrcvvaxh8hl-ncps-config.json fsck
```

After B2/B3 pass, the human re-runs `dply .#aether` — the deploy should
complete without any repo change. Recommended order: **B first** (unblocks
the pending deploy immediately), then A through the normal review flow.

Safety notes: chown changes only ownership; file contents, modes and the
DB are untouched; the ncps service keeps running throughout (no restart
needed — it opens files per request). Reversible by chowning back, though
there is no reason to.

## Part C — cleanup + prevention (open decisions for the human)

1. **Orphaned chunk files** (52,163 files, 1.9 G in
   `/mnt/longhorn/ncps/store/chunk/`): DB has zero chunk records, so nothing
   references them and no client can be streaming them (CDC disabled).
   Deletion is safe anytime but destructive — propose doing it in the
   nightly maintenance window (22:00–06:00) per inventory convention.
   Command: `sudo find /mnt/longhorn/ncps/store/chunk -type f -delete`
   (plus the now-empty shard dirs).
2. **267 orphaned whole NARs**: `ncps fsck --dry-run` first to preview,
   then either `--repair` or a targeted manual delete. Open: which one.
3. **Prevention note** in `hosts/andromeda/ncps.nix` (comment): manual ncps
   maintenance commands must run as `sudo -u ncps`, never root — the
   root-run migration on 2026-12-29 caused this outage.
4. **Monitoring** (open): weekly `ncps fsck` systemd timer on andromeda
   and/or alerting on `"permission denied"` in the ncps journal, so cache
   rot is detected instead of silently masked by Part A.
5. **Incident record**: `docs/decisions/2027-01-ncps-root-owned-nars.md`
   (referenced by the Part A comment).

## Verification plan (stage 03)

- B2/B3 return 200 for the previously-failing NARs; fsck shows 0
  permission-related issues.
- Human re-runs `dply .#aether` successfully.
- Stage 02 dry-builds pass for all 7 affected hosts; human reviews
  `jj diff` in the workspace before any switch/deploy (deployment is a
  human decision).
- After activation on meridian: `nix config show fallback` → `true`.

## Process notes

- Workspace `/etc/nixos-cache-heal` created per repo AGENTS.md (sudo mkdir
  + chown because `/etc` is not writable by the `michael` user; verified
  with `jj workspace list`), rebased onto the main checkout's `@-`
  (`tp` / 199fd9e). Stage folders copied to the workspace root.
- The template `AGENTS.md` was intentionally **not** copied over the
  repo's own `AGENTS.md` in the workspace, to avoid shadowing the critical
  rules; the repo-root pointer lives in this file instead.
- All investigation so far was read-only (curl probes, journal reads,
  sqlite read-only queries, `ncps fsck` without flags). The only writes
  made: the two stage artifacts in this workspace, plus `verified_at`
  timestamps that `ncps fsck` itself stamps on nar_file rows.
