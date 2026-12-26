# RB-1 — History purge package (prepared 2026-12-25, agent; HUMAN EXECUTES)

Scope: NC-12, NC-07, NC-02/NC-05 history parts. Prepared after fix-plan
passes 2–4 landed (RB-1 pre-condition met). Nothing in this package has been
applied; every step is for the human to execute. No secret values appear in
this document — paths, short SHAs, counts and branch names only. The raw
scan report was kept outside the repo (`/tmp/rb1-gitleaks.json`, redacted)
and should be shredded after use.

**Status update 2026-12-26:** all §7 decisions settled with the human (see
§7 Decisions record). All §3 urgent rotations completed (RB-2c + pass 5).
Re-verified state: local `main` == `origin/main` (the "23 ahead / don't
push" warning is moot — the line was pushed without the raw outputs);
`reports/raw/` confirmed present ONLY in local `refs/jj/keep/*`, never on
any origin ref (no new public exposure). Public exposure map (§2) re-verified
accurate. Purge is now hygiene, not urgent risk mitigation. Timing: no rush
(human decision).

## 1. Verified current state (fresh full-ref scan, 2026-12-25 evening)

- `gitleaks git` over all refs (incl. `refs/jj/keep/*`): **4479 commits
  scanned, 4121 findings, 92 distinct paths** (audit-time scan was 3358
  findings / 301 commits; history has grown and `--all` covers more refs).
- Topology: the local line is **23 commits ahead of `main`**; `main` is
  synced with `origin` (public repo `MasterMidi/nixos-config`). Remote
  branches (7): `main`, `backup-main`, `copilot/fix-flake-check-workflow`,
  `feature/auto-update-kuma-ip-for-qbit`,
  `issue/21-create-issues-from-nix-build-warnings-errors`,
  `task/configure-local-nix-build-cache`,
  `task/switch-deploy-rs-deployment-tool`. No tags.
- Working tree is clean of trackable secrets: current-tree `gitleaks dir`
  shows only the 2 accepted NC-04 `OAUTH_CLIENT_ID` findings (dead files
  `karakeep.nix:28`, `open-webui.nix:17`) plus the known untracked
  `infra/.terranix/hcloud-storage-box/terraform.tfstate` on disk (NC-05 /
  RB-3).

## 2. Public-vs-local exposure map (verified per remote branch)

Checked by ancestor-walking every path-touching commit against each
`origin/*` ref after `git fetch origin '+refs/heads/*:refs/remotes/origin/*'`.
Numbers = path-touching commits that are ancestors of the branch.

| Exposure | main | backup-main | copilot/* | feature/* | issue/21 | task/configure | task/switch-deploy |
|---|---|---|---|---|---|---|---|
| GitHub fine-grained PAT (`hosts/shared/core/nix.nix`) | 10 | 10 | 10 | 9 | 10 | 10 | 10 |
| k8s cluster-admin private key (`dendritic-modules/k8s/cluster-adm.nix`) | 3 | 0 | 0 | 0 | 0 | 2 | 0 |
| Cloudflare API key (old `machines/servers/nova/…`, `hosts/servers/nova/…`) | 2 | 1 | 1 | 7 | 1 | 2 | 1 |
| `hosts/david/recyclarr/secrets.yml` + monitoring | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| `k8s/dawarich.nix` history values | 5 | 0 | 0 | 0 | 0 | 3 | 0 |
| `k8s/trek.nix` history values | 5 | 0 | 0 | 0 | 0 | 4 | 0 |
| `hosts/andromeda/containers/penpot.nix` literals | 3 | 0 | 0 | 0 | 0 | 0 | 0 |
| `AGENTS.md` old-version findings | 25 | — | — | — | — | — | — |
| `k8s/media-stack/{cross-seed,linkwarden}.yaml`, `k8s/linkwarden.nix` | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `.jjconflict-*` artifacts (all) | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Audit raw outputs (`docs/security/2026-12-25/reports/raw/**`) | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `infra/.terranix/**` tfstates | not in ANY ref's history (see §3) | | | | | | |

## 3. Pre-purge rotations — ALL COMPLETED 2026-12-26 (was: URGENT)

1. **GitHub fine-grained PAT — DONE.** PATs deleted at GitHub (RB-2c,
   2026-12-26). Current gh tokens are local OAuth tokens, not repo-exposed.
2. **k8s cluster-admin key — DONE.** Confirmed the leaked key was the LIVE
   admin credential; rotated via fix-plan pass 5 (client-CA replacement on
   andromeda, 2026-12-26). Eviction proven: old pair rejected
   (Unauthorized), new pair live. Full record:
   `investigations/item2-cluster-admin-key.md`.
3. **Cloudflare API key + `hosts/david` recyclarr — DONE.** Terranix CF
   token verified NOT in any of 5275 commits (kept). david retired; values
   dead.
4. **~~DO NOT push~~ — MOOT.** Local main == origin/main as of 2026-12-26;
   the line was pushed without the raw outputs. `reports/raw/` verified
   present only in local `refs/jj/keep/*`, never on any origin ref.
5. **`infra/.terranix` correction to NC-05:** the tfstates appear in **no
   ref's history** (`git log --all -- infra/.terranix` empty; zero gitleaks
   findings) — most likely never snapshotted (jj `snapshot.max-new-file-size`
   skips large files with only a warning). They are a disk-only exposure:
   RB-3 (relocation) still stands; RB-2d (rotation) was DECLINED by the
   human 2026-12-26 (accepted risk). NC-05's "history purge" part is a
   non-issue; keep RB-1 path rules for `infra/.terranix/` anyway as
   belt-and-braces.

## 4. Purge inventory by category

### A. Path-purge — local-only (no public impact, zero risk to remotes)
- `.jjconflict-*` (all conflict artifacts; glob)
- `docs/security/2026-12-25/reports/raw/**` (committed plaintext audit
  evidence; the sops archive `raw.tar.gz.sops` stays)
- `k8s/media-stack/cross-seed.yaml`, `k8s/media-stack/linkwarden.yaml`,
  `k8s/linkwarden.nix`, root `k8s.yaml`

### B. Path-purge — public (deleted/old-layout paths)
- `machines/**` (old layout incl. `servers/nova` Cloudflare key,
  `servers/andromeda` penpot/open-webui/karakeep/aura/mealie/hoarder)
- `hosts/servers/**`, `hosts/desktop/jason/**`, `hosts/david/**`,
  `hosts/shared/core/nix.nix` (GitHub PAT)
- ~~optional: `dendritic-modules/programs/agent-skills/modern-web-guidance/guides/security/client-side-encryption.md`~~
  — **DECIDED 2026-12-26: SKIP** (human decision; findings are documentation
  examples, not real credentials).

### C. Value-scrub — live files, keep history (`--replace-text`)
- `dendritic-modules/k8s/cluster-adm.nix` — 147 `private-key` findings;
  current version clean. **DECIDED 2026-12-26: exact-value patterns**
  (human choice over DOTALL regex). Build the replace-text patterns file
  locally by extracting exact PEM blocks from history
  (`git show <sha>:<path>`), never commit it, shred after use.
- `k8s/dawarich.nix` (13), `k8s/trek.nix` (12) — history-only values;
  current versions are kluctl templates. Secrets already rotated
  (RB-2a, 2026-12-26); scrub is hygiene.
- `AGENTS.md` — 2 findings in old versions only; current clean.
- `hosts/andromeda/containers/penpot.nix` — 14 findings; dead-kept file
  (see D — covered by the §4D scrub).

### D. Dead-kept files — DECIDED 2026-12-26: scrub values (human chose scrub over agent-recommended purge+re-add)
`hosts/andromeda/containers/{penpot,mealie,sonarr}.nix`,
`hosts/andromeda/containers/jellyfin/aura.nix`,
`hosts/aether/containers/headscale.nix` (all unimported, services dead,
current versions neutered in pass 4).
- **Decision: scrub** (`--replace-text`). Keeps file history. **Critical
  consequence:** the scrub list must be built by extracting values by
  KEY NAME across ALL historical versions of each file (walk every commit
  that touched the path, `git show <sha>:<path>`, pull the value for each
  known secret key name) — NOT from gitleaks findings alone, because
  gitleaks missed weak/low-entropy literals (mealie
  `POSTGRES_PASSWORD="mealie"`, 12-char SMTP password, 21-char
  `OPENAI_API_KEY`). Values may differ across commits; collect every
  distinct value per key.
- **Key names per file** (from pass-4 / NC-11 pattern scan):
  - `headscale.nix`: `client_secret`
  - `penpot.nix`: `POSTGRES_PASSWORD`, `PENPOT_SECRET_KEY`,
    `PENPOT_DATABASE_PASSWORD`, `PENPOT_OIDC_CLIENT_SECRET`,
    `PENPOT_SMTP_PASSWORD`
  - `aura.nix`: `MediaServer.Token`, `TMDB.APIKey`
  - `mealie.nix`: `POSTGRES_PASSWORD` (×2), `OPENAI_API_KEY`
  - `sonarr.nix`: CF-Access pair (client id + service token in the
    `kuma.bazarr.http.headers` label; line removed in pass 4)
- Non-secrets deliberately NOT scrubbed: OAuth client IDs (NC-04,
  accepted — public by design), boolean flags, key paths, empty values.
- Build the patterns file locally (same exact-value mechanism as §4C),
  never commit it, shred after use.

## 5. filter-repo mechanics & jj-colocated risks

- Path purges: repeated `--path <p> --invert-paths`. Value scrubs:
  `--replace-text <patterns-file>` (`literal==>replacement` or
  `regex:…==>…`; default replacement `***removed***`).
- **filter-repo removes the `origin` remote** — re-add
  `git remote add origin git@github.com:MasterMidi/nixos.git` afterwards.
- **`refs/jj/keep/*` pin old commits.** Ensure filter-repo rewrites them
  or delete them afterwards, otherwise old objects stay reachable
  locally. Then `git reflog expire --expire=now --all && git gc
  --prune=now --aggressive`.
- **jj working copy:** start from a clean, empty, described `@`. After the
  rewrite, `@`'s parent linkage will be broken — expect to run
  `jj git import`, inspect `jj log`/`jj st`, and re-create `@` on the
  rewritten tip (`jj new <rewritten-tip>`) if needed. Old oplog entries
  remain locally (cosmetic; they reference now-GC'd commit IDs).
- **Bookmarks:** filter-repo rewrites local refs; remote-tracking refs
  were fetched into `refs/remotes/origin/*` for the exposure map — clean
  those up or let the force-push overwrite them. The deleted bookmark
  `task/configure-local-nix-build-cache` needs `jj git push --deleted`
  consideration.
- **REHEARSE ON A MIRROR FIRST** (mandatory): `git clone --mirror` to
  /tmp → run the full filter-repo command there → `gitleaks git` re-scan
  of the mirror → `jj git clone` the rewritten mirror and verify
  `jj log`/`jj st`/bookmark behavior → only then touch the real repo.

## 6. Execution runbook (human)

0. Pre-flight: §3 rotations ALL DONE (2026-12-26). Confirm clean working
   copy; all work committed/described. Timing: no rush (human decision
   2026-12-26) — schedule at convenience.
1. Backup: `git bundle create ~/nixos-pre-purge.bundle --all` and
   `cp -r .jj ~/nixos-jj-backup-$(date +%F)` (local safety net; store
   securely — the bundle contains the secrets being purged).
2. Rehearse on a mirror clone per §5; gate: mirror re-scan clean +
   jj clone behaves.
3. Real run: the agreed filter-repo command (path list per §4 A/B/D +
   replace-text per §4 C); re-add origin.
4. Ref hygiene per §5 (keep-refs, reflog, gc).
5. jj recovery per §5; verify `jj st` clean, `jj log` sane, bookmarks
   correct; smoke-test the workflow (`jj st && nixos-rebuild dry-build
   --flake .#meridian`).
6. Verify: fresh full-ref `gitleaks git` re-scan — expected residuals
   ONLY the 2 accepted NC-04 `OAUTH_CLIENT_ID` findings (public client
   IDs by design); everything else zero.
7. Force-push all 7 remote branches (`jj git push --all --bookmark …`
   or git push --force per branch); handle the deleted bookmark
   (`task/configure-local-nix-build-cache` via `jj git push --deleted`).
   **DECIDED 2026-12-26: do NOT push any of the 4 local-only task
   bookmarks** (`task/dead-code-cleanup-plan`, `task/homelab-monitoring`,
   `task/k8s-namespace-reorg`, `task/add-stalwart-laya-mta-hook`) — leave
   them local; they will be rewritten by the purge like everything else.
8. Fresh-clone verification: clone the remote to /tmp, run `gitleaks
   git` there — same expected residuals. **Machines with checkouts needing
   re-clone/hard-reset (DECIDED 2026-12-26): meridian, zenith.** Notify
   before starting.
9. GitHub-side residuals: old SHAs stay reachable via direct URL until
   GitHub GC; optionally contact GitHub support to purge cached views.
   Rotation (§3) is the real protection; the purge is hygiene.
10. Record done + date in `fix-plan.md` (RB-1 row) and the affected
    findings' `status_note` (NC-12, NC-07, NC-02, NC-05).

## 7. Decisions record — settled with the human 2026-12-26

1. **§4 D dead-kept files: SCRUB values** (human chose scrub over the
   agent-recommended purge+re-add). Consequence: scrub list must be built
   by key-name extraction across all historical versions, not from
   gitleaks alone — see §4D for the per-file key names. File history is
   preserved.
2. **§4 C cluster-adm.nix scrub method: exact-value patterns file**
   (human choice over DOTALL regex).
3. **§4 B skill-guide markdown: SKIP** (not added to the purge; doc
   examples, not real credentials).
4. **Bookmarks: push NONE of the 4 local-only task bookmarks after the
   purge** (human: "none"). **Machines with checkouts needing
   re-clone/hard-reset: meridian, zenith.**
5. **Timing: NO RUSH** (human decision). All live risks already rotated;
   schedule the purge at convenience.
