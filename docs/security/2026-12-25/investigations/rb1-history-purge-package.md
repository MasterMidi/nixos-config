# RB-1 — History purge package (prepared 2026-12-25, agent; HUMAN EXECUTES)

Scope: NC-12, NC-07, NC-02/NC-05 history parts. Prepared after fix-plan
passes 2–4 landed (RB-1 pre-condition met). Nothing in this package has been
applied; every step is for the human to execute. No secret values appear in
this document — paths, short SHAs, counts and branch names only. The raw
scan report was kept outside the repo (`/tmp/rb1-gitleaks.json`, redacted)
and should be shredded after use.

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

## 3. URGENT — independent of, and before, the purge

1. **Rotate the GitHub fine-grained PAT NOW (RB-2c).** It is public on all
   7 remote branches; a PAT in public history may still be valid. Purge
   does not revoke anything — rotation is the only real protection.
2. **Verify and revoke the k8s cluster-admin key (RB-2c).** Public on
   `origin/main`. Check whether the historical key/cert is still trusted
   by the k3s cluster (compare against current `/var/lib/rancher/k3s`
   server CA / `kubectl config view` client certs); revoke+reissue if yes.
3. **Rotate the Cloudflare API key and the `hosts/david` recyclarr
   values (RB-2c).** Public on all branches.
4. **DO NOT push the current local line before the purge.** The audit raw
   outputs (630 findings in `tailscale-status.json` alone, plus
   `vulnix.json`, `pods-all.json`) exist only in the 23 unpushed commits;
   pushing now would publish them.
5. **`infra/.terranix` correction to NC-05:** the tfstates appear in **no
   ref's history** (`git log --all -- infra/.terranix` empty; zero gitleaks
   findings) — most likely never snapshotted (jj `snapshot.max-new-file-size`
   skips large files with only a warning). They are a disk-only exposure:
   RB-3 (relocation) + RB-2d (rotation) still stand; if a tfstate was ever
   pushed from another machine, GitHub's unreachable-object cache may
   retain it — another reason to rotate. NC-05's "history purge" part is
   likely a non-issue; keep RB-1 path rules for `infra/.terranix/` anyway
   as belt-and-braces.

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
- optional: `dendritic-modules/programs/agent-skills/modern-web-guidance/guides/security/client-side-encryption.md`
  (deleted doc; findings are documentation examples — low risk, decide)

### C. Value-scrub — live files, keep history (`--replace-text`)
- `dendritic-modules/k8s/cluster-adm.nix` — 147 `private-key` findings;
  current version clean. Multiline PEM blocks: build the replace-text
  patterns file locally by extracting exact blocks from history
  (`git show <sha>:<path>`), never commit it, shred after use. Regex
  alternative needs DOTALL — verify in rehearsal.
- `k8s/dawarich.nix` (13), `k8s/trek.nix` (12) — history-only values;
  current versions are kluctl templates.
- `AGENTS.md` — 2 findings in old versions only; current clean.
- `hosts/andromeda/containers/penpot.nix` — 14 findings; dead-kept file
  (see D).

### D. Dead-kept files — human decision: scrub vs purge+re-add
`hosts/andromeda/containers/{penpot,mealie,sonarr}.nix`,
`hosts/andromeda/containers/jellyfin/aura.nix`,
`hosts/aether/containers/headscale.nix` (all unimported, services dead,
current versions neutered in pass 4).
- **Scrub** keeps file history but must cover values gitleaks never
  flagged (weak/low-entropy literals: mealie `POSTGRES_PASSWORD="mealie"`,
  12-char SMTP password, 21-char `OPENAI_API_KEY`) — the scrub list must
  come from the NC-11 pattern-scan key names, not from gitleaks alone.
- **Purge+re-add** (`--path` the file, then re-commit the current clean
  version after the purge) guarantees removal of every historical value,
  at the cost of losing those files' history. Recommended for dead files.
- Recommendation: purge+re-add for all five (dead code, history loss
  acceptable); scrub only if file history must be preserved.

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

0. Pre-flight: complete §3 items 1–3 (rotations); confirm nothing has
   been pushed since 2026-12-25 evening; clean working copy; all work
   committed/described.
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
   or git push --force per branch); handle the deleted bookmark.
8. Fresh-clone verification: clone the remote to /tmp, run `gitleaks
   git` there — same expected residuals. Other machines with checkouts
   must re-clone or hard-reset (list them before starting).
9. GitHub-side residuals: old SHAs stay reachable via direct URL until
   GitHub GC; optionally contact GitHub support to purge cached views.
   Rotation (§3) is the real protection; the purge is hygiene.
10. Record done + date in `fix-plan.md` (RB-1 row) and the affected
    findings' `status_note` (NC-12, NC-07, NC-02, NC-05).

## 7. Open decisions for the human

1. §4 D: scrub vs purge+re-add for the five dead-kept files (agent
   recommends purge+re-add).
2. §4 C: cluster-adm.nix scrub method (exact-value patterns file vs
   DOTALL regex) — rehearsal determines feasibility.
3. §4 B: include the deleted skill-guide markdown in the purge?
4. Which local-only bookmarks (`task/dead-code-cleanup-plan`,
   `task/homelab-monitoring`, `task/k8s-namespace-reorg`,
   `task/add-stalwart-laya-mta-hook`) should be pushed after the purge,
   and which machines hold other checkouts that need re-clone notices.
5. Maintenance window / timing for the force-push.
