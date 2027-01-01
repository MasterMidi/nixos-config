# Fix plan — 2026-12-25 audit, Phase 0 (repo exposure & secrets)

Source: `docs/security/2026-12-25/` (findings.json + triage.md + audit.md),
main checkout `/etc/nixos`. Plan date: 2026-12-25. Planner: main agent with
the human. Status: APPROVED (plan gate 2026-12-25, "Approve + both flags") —
IN PROGRESS.

Working set: 10 open Phase-0 findings — NC-01, NC-02, NC-03, NC-05, NC-07,
NC-09, NC-10, NC-11, NC-12, NC-21 (scope "Phase 0 only" confirmed by the user
on 2026-12-25). Accepted/closed findings untouched. Bucket split: 1
investigation, 3 agent fix passes, 3 human runbook items, 0 projects.

Ordering rule: **dependency, not severity** — investigation first (it changes
the runbook scope), then untrack/ignore, then renames, then sops migration;
history purge and rotations last (human runbook).

Note on repo state: the audit work was originally produced in a dedicated
workspace (`/etc/nixos-security-audit`); on 2026-12-25 evening the user
consolidated that line into the main checkout (lessons + triage commits now
on main, audit workspace removed). All planning verifications were re-run on
the main line and match. The plaintext `reports/raw/` outputs are no longer
on disk — only the sops-encrypted `raw.tar.gz.sops` archive remains; raw
evidence is re-derived at pass time (decrypt via the security-audit skill's
`scripts/decrypt-raw.sh`, or fresh tool runs).

## Planning discoveries (read-only, verified 2026-12-25 on the main line)

1. **NC-10 is a false positive.** Every secret-looking assignment in
   `k8s/*.nix` is a kluctl template `{{ secrets.<key> }}` rendered at deploy
   time from the sops-encrypted `k8s/secrets.yaml` (wired via
   `k8s/cluster.nix:36` `kluctl.deployment.vars`). Comprehensive scan: 27
   template assignments, 0 literal secret values; the only non-template
   matches are non-secret identifiers (`token_auth_method` value, three k8s
   object names) plus one literal `CIFS_USERNAME` (username, not password —
   flag (b) below). All referenced template keys exist in
   `k8s/secrets.yaml`. The audit's reported "value lengths" match
   template-string lengths exactly (e.g. `{{ secrets.newt }}` = 18 chars =
   reported length 18). → Pass 1 records evidence and closes NC-10 as
   not-a-finding. Consequence: NC-10's values were never exposed via the
   repo; they drop out of the rotation runbook except where history shows
   otherwise (discovery 3).
2. **NC-01/02/03/11 are real plaintext literals** in `hosts/` (verified
   redacted — lengths only, re-verified on main): `headscale.nix:112`
   client_secret (32); `penpot.nix:103/116` (63/32); `aura.nix:57`
   TMDB.APIKey (239) and `:48` Mediux token (32); `penpot.nix:122` SMTP
   password (12) and `:32` DB password; `sonarr.nix:50` CF-Access pair;
   `mealie.nix:31,85` DB password (6, weak default). These get the sops
   migration (pass 4).
3. **History exposure mapped** (from the redacted
   `reports/raw/nixos-config/gitleaks-history.json` as it existed in the
   audit workspace, 3358 findings; re-derive at execution time from
   `raw.tar.gz.sops`): working-tree literals also appear in `.jjconflict-*`
   copies; history-only exposures: `k8s/dawarich.nix` (13 findings),
   `k8s/trek.nix` (12), `k8s/linkwarden.nix` +
   `k8s/media-stack/{linkwarden,cross-seed}.yaml` (deleted files),
   `dendritic-modules/k8s/cluster-adm.nix` (147 — cluster-admin private
   key), GitHub PAT (`hosts/shared/core/nix.nix`), Cloudflare API key (old
   `nova` layout), `hosts/david/recyclarr/secrets.yml`. NO history findings
   for the bitmagnet/pocketid/qui/immich/lldap/longhorn/newt/paperless/
   spoolman/obsidian k8s values — templates then and now.
4. **Tracked junk confirmed** (re-verified on main): 8 stage-dir files
   (`00-brainstorm/`…`03-verify/`), 70-byte stub `flake.lock`, 13
   `infra/.terranix/` files (incl. tfstates with Storage Box credentials).
   No `.jjconflict-*` files tracked in the current working copy (history
   only). `flake.nix:5` resolves inputs from `.tack/` at eval time, so
   untracking the stub `flake.lock` is safe (a local ephemeral lock may be
   regenerated; it will be ignored).
5. **Flags — decided at the plan gate 2026-12-25 ("Approve + both flags")**:
   (a) `k8s/secrets.yaml` also lacks the `.sops.` suffix — APPROVED for
   rename in pass 3 (with `k8s/cluster.nix:36` update); (b)
   `k8s/longhorn.nix:42` `CIFS_USERNAME` is a 61-char literal while
   `CIFS_PASSWORD` is a template — a username, not a password — APPROVED for
   migration to a template key in pass 4; (c) NC-03's aura TMDB key may be
   the same value as the existing `TMDB_API_KEY` sops secret (used by
   bitmagnet) — compare by SHA-256 hash at pass time, reuse if identical.

## Passes (in execution order)

| # | Pass | Findings | Owner | Pre-flight gates | Verification | Rollback | Status |
|---|------|----------|-------|------------------|--------------|----------|--------|
| 1 | NC-10 investigation & closure | NC-10 | agent (read-only + bookkeeping) | none | evidence file + re-scan output in audit dir | finding re-openable | verified-closed |
| 2 | Untrack junk + ignore rules | NC-21, NC-07 (ignore part), NC-05 (untrack part) | agent | files stay on disk | `jj file list` clean; dry-build evals | `jj file track` / `jj abandon` | verified-closed |
| 3 | Sops file renames (incl. approved flag (a): `k8s/secrets.yaml`) | NC-09 + flag (a) | agent | — | dry-build `.#andromeda`; sops decrypt-to-null check | rename back / `jj abandon` | verified-closed (commit pending approval) |
| 4 | Neuter plaintext literals in dead files (RE-PLANNED at gate; flag (b) moot) | NC-01, NC-02, NC-03, NC-11 | agent | — | literal re-scan = 0; gitleaks re-scan (only accepted NC-04 client IDs remain); dry-build smoke | `jj abandon` | verified-closed (commit pending approval) |
| 5 | k3s client-CA rotation (evict live leaked admin key) | NC-12 (cluster-admin part) | agent + human gate | backup + maintenance window | old pair rejected, new pair works | restore data-dir backup | EXECUTED + verified 2026-12-26 (eviction proven, new pair live); sops update + records pending commit; residuals: HM switch on clients, dawarich/trek deploy |
| RB-1 | History purge + force-push | NC-12, NC-07/02/05 (history parts) | agent-driven, gated | passes 2–4 landed; §3 rotations done; pre-flight re-scan 2027-01-01 | gitleaks history re-scan clean | pre-purge bundle backup (~/nixos-pre-purge.bundle + ~/nixos-jj-backup-2027-01-01) | 2027-01-01 - LOCAL PURGE DONE + VERIFIED (agent-driven, user-gated): mirror rehearsal passed first; real run rewrote 5479 commits; keep-refs deleted + gc; jj re-initialized (oplog reset, cosmetic); main advanced to rewritten line tip (20 unpushed commits preserved); pr/* local ref copies removed; fresh full scan = 6 residuals, all public-by-design (2 OAuth client IDs + 2 age public keys x2 commits); dry-build .#meridian rc=0. 2027-01-01 - FORCE-PUSH DONE (user-gated): 6 branches force-pushed to GitHub (main incl. 21 local commits, backup-main, copilot/*, feature/*, issue/21, task/switch-deploy-rs) - jj required track + conflict-resolution per bookmark post-reinit; GitHub repo had been renamed to MasterMidi/nixos-config (push applied despite rename notice; remote URL not yet updated locally). Fresh-clone verification: all pushed branches clean (0 old-path commits). ACCEPTED RESIDUALS (user decisions): (1) 18 PR refs keep pre-purge commits; (2) remote task/configure-local-nix-build-cache branch left pointing at FULL pre-purge history (user declined both deletion and rewritten force-push after being informed it publicly exposes the GitHub PAT, cluster-admin key, CF keys and david secrets) - recorded as accepted residual, revisit recommended; (3) jj --deleted push stuck post-reinit, plain git push exception declined. PENDING: zenith checkout re-clone/hard-reset (old SHAs); remote URL update to nixos-config. 2027-01-01 - residuals FORMALLY ACCEPTED at security-patch gate (18 PR refs + stale remote branch task/configure-local-nix-build-cache; all exposed values dead or rotated) - NC-12 CLOSED. Cleanup still PENDING: zenith checkout re-clone/hard-reset; remote URL update |
| RB-2 | Secret rotation (tiered) | NC-01/02/03/11, NC-12 history-only, NC-05 | human | pass 4 landed (sops refs in place) | provider-side confirm + login tests | n/a | in progress — 2026-12-26 round recorded in runbook below; cluster-admin key escalated to pass 5; 2026-12-27 rescan added RB-2f..RB-2o (8 newly verified live exposures, see runbook); RB-2f done 2026-12-29 |
| RB-3 | tfstate relocation + Storage Box rotation | NC-05 | human | pass 2 landed | `tofu plan` from new location | move back | pending |
| 6 | recyclarr hostPath permission fix (root initContainer chown) | K8-27 (new, from RB-2g verification) | agent | — | `recyclarr sync sonarr --preview` completes; daily sync resumes | `jj abandon` + `kubectl rollout undo` | EXECUTED + verified 2026-12-31 (initContainer exit 0, ownership now uid 1000, sync proceeds to config validation) |
| 7 | recyclarr v9.4.0 upgrade (server mode), fail-closed on naming | K8-27 (naming part) | agent + human (sops key) | `recyclarr_api_key` (>=32 chars) added to `k8s/secrets.sops.yaml` by human; CPU sse4_2+popcnt verified; image tag verified on GHCR | pod fails closed on the invalid media_naming keys (NO syncs run - deliberate, avoids applying months of guide drift); server logs show the naming config error | image back to 8.8.1 + `jj abandon` | EXECUTED + verified 2026-12-31 (server started; fail-closed achieved via v9 duplicateInstanceName - both `main` instances leftOut, no syncs run; schedule loaded correctly). NOTE: agent leaked the first API key into the session transcript during an API query (redaction failure); human rotated the key (verified differs, 64 chars) - running pod still holds the old key until pass 8 deploys |
| 8 | recyclarr media_naming key fix + unique instance names (imdb movies / tvdb shows) | K8-27 (naming part) | agent | pass 7 deployed; human picked keys from suggestions (jellyfin-imdb / jellyfin-tvdb); API key rotated | server starts with instances enabled; `sync --preview` reviewed by human BEFORE the midnight scheduled sync | revert keys + instance names | EXECUTED + verified 2027-01-01 (instances valid; preview reviewed; human chose "apply now"; manual sync applied cleanly - K8-27 CLOSED) |

One pass = one jj change; bookkeeping (`findings.json` status notes, this
plan's progress log) rides along in each pass's change, human-approved at each
gate. No pass starts until the previous one is verified-closed or explicitly
deferred by the human.

## Pass detail

### Pass 1 — NC-10 investigation & closure
- **Findings:** NC-10 (critical — k8s "literal secrets", confirmed false
  positive).
- **Owner:** agent, read-only investigation + bookkeeping.
- **Work:** re-run the template-vs-literal classification scan over all
  `k8s/*.nix`; verify every referenced key exists in `k8s/secrets.yaml`;
  verify `k8s/cluster.nix` wires `secrets.yaml` via kluctl deployment vars;
  write evidence to
  `docs/security/2026-12-25/investigations/nc-10-verification.md` (no secret
  values — template names and lengths only); update `findings.json`: NC-10 →
  `closed` with date + note + evidence path; update summary counts; log here.
- **Files:** `docs/security/2026-12-25/investigations/nc-10-verification.md`,
  `findings.json`, `fix-plan.md`.
- **Verification:** evidence file present; re-scan output matches; finding
  closed with evidence.
- **Rollback:** re-open finding (bookkeeping only).
- **Dependencies:** none. Blocks: RB-2 scope (rotation list).
- **Status:** verified-closed 2026-12-25 — evidence at
  `investigations/nc-10-verification.md` (27 templates, 5 non-template
  non-secrets, 0 missing key refs); NC-10 closed in `findings.json`
  (by_status now 81 open / 10 accepted / 10 closed).

### Pass 2 — untrack junk + ignore rules
- **Findings:** NC-21 (stage dirs, stub flake.lock, .terranix tracking),
  NC-07 (ignore-rules part), NC-05 (untrack part).
- **Files:** `.gitignore`; untrack via `jj file untrack`: the 8 stage-dir
  files, `flake.lock`, 13 × `infra/.terranix/**`.
- **`.gitignore` additions:** `.jjconflict-*`, `/flake.lock`,
  `/00-brainstorm/`, `/01-plan/`, `/02-implement/`, `/03-verify/`
  (`infra/.terranix/` already present).
- **Pre-flight:** confirm `jj file untrack` semantics (files remain on disk);
  flake eval without tracked lock verified safe (`flake.nix:5` imports
  `./.tack`).
- **Dry-run:** `jj st && nixos-rebuild dry-build --flake .#<host>` (eval
  check).
- **Apply:** only after human approval of the diff.
- **Verification:** `jj file list` shows none of the untracked paths;
  dry-build succeeds; colocated `git ls-files` clean.
- **Rollback:** `jj file track <paths>` or `jj abandon` (files never left
  disk).
- **Note:** on-disk relocation of tfstate outside the repo = RB-3 (human),
  not this pass.
- **Status:** verified-closed 2026-12-25 — 22 paths untracked (8 stage
  files, stub `flake.lock`, 13 `infra/.terranix` files; all remain on
  disk); `.gitignore` ignores `.jjconflict-*`, `/flake.lock`, root stage
  dirs. Verified: `jj file list` 0 matches; dry-build `.#meridian` rc=0;
  toplevel drvPath evals. NC-21 closed; NC-07/NC-05 open with progress
  notes (RB-1/RB-3/RB-2d).

### Pass 3 — sops file renames (NC-09 + approved flag (a))
- **Files:** `hosts/andromeda/secrets/secrets.yaml` → `secrets.sops.yaml`;
  `hosts/andromeda/secrets/attic.env` → `attic.sops.env`; update
  `hosts/andromeda/secrets/default.nix` (`defaultSopsFile`,
  `sopsFile = ./attic.env`); root `.sops.yaml` creation_rules already match
  `hosts/andromeda/secrets/.*\.(yaml|env)$` — verify post-rename, adjust only
  if needed.
- **Approved extension (flag (a)):** also rename `k8s/secrets.yaml` →
  `k8s/secrets.sops.yaml` + update `k8s/cluster.nix:36`
  (`file = ./secrets.yaml`); root `.sops.yaml` k8s creation_rule
  (`k8s\/.*\.(yml|yaml|json|env|ini|conf)$`) still matches the new name —
  verify post-rename.
- **Dry-run:** `jj st && nixos-rebuild dry-build --flake .#andromeda`.
- **Verification:** dry-build evals; `sops -d <file> > /dev/null` succeeds
  for the renamed files (encryption intact, no values printed); no remaining
  references to old names.
- **Rollback:** rename back / `jj abandon`.
- **Dependencies:** before pass 4 (migration writes new keys into the renamed
  files).
- **Status:** verified-closed 2026-12-25 — renamed
  `hosts/andromeda/secrets/secrets.yaml` → `secrets.sops.yaml`,
  `hosts/andromeda/secrets/attic.env` → `attic.sops.env`, and (flag a)
  `k8s/secrets.yaml` → `k8s/secrets.sops.yaml`; references updated in
  `hosts/andromeda/secrets/default.nix` (defaultSopsFile + attic sopsFile),
  `k8s/cluster.nix:36`, `k8s/README.md:10`, `infra/README.md:63`,
  `infra/hcloud-storage-box.nix:37`. `.sops.yaml` creation_rules needed no
  change (all host/k8s rules match `\.(yml|yaml|json|env|ini|conf)$`).
  Verified: all three renamed files `sops -d` rc=0 (no values printed); no
  stale references to old names; `nixos-rebuild dry-build .#andromeda` rc=0;
  `nix build .#k8s-manifests` rc=0. NC-09 closed in `findings.json`
  (by_status: 79 open / 10 accepted / 12 closed). **Gate-approved extension**
  (same pass, user chose "Approve + extend renames"): also renamed
  `dendritic-modules/secrets/secrets.yaml` → `secrets.sops.yaml`,
  `dendritic-modules/secrets/kubeconfig-andromeda.yaml` →
  `kubeconfig-andromeda.sops.yaml`,
  `dendritic-modules/users/_src/michael/common/secrets/secrets.yaml` →
  `secrets.sops.yaml`; references updated in
  `dendritic-modules/secrets/secrets.nix` (incl. commented defaultSopsFile),
  `dendritic-modules/secrets/kubeconfig-andromeda.nix`,
  `dendritic-modules/users/_src/michael/common/default.nix` (3×),
  `docs/plans/04a-netbird-vpn-mesh.md:289`. The
  `dendritic-modules/k8s/cluster-adm.nix:9` `generate "kubeconfig-andromeda.yaml"`
  is a rendered store-file name, not a source reference — deliberately left.
  Creation-rule note: the three dendritic-modules files match the shared
  unanchored `secrets/.*` rule (any path containing `secrets/`), the same rule
  as before the rename — key coverage unchanged. Extension verified: sops
  decrypt rc=0 ×3, no stale references, dry-build rc=0 for `.#meridian`,
  `.#andromeda`, `.#aether`. Change pending commit approval.

### Pass 4 — neuter plaintext literals in dead files (RE-PLANNED at gate)
- **Re-plan trigger (investigation, 2026-12-25):** every literal-bearing file
  named by NC-01/02/03/11 is dead code — unimported, never evaluated; the
  services do not run from them. andromeda podman runs only
  `mediaserver-newt` + `mediaserver-searxng`; aether runs
  pangolin/gerbil/vaultwarden/traefik. Git history shows the deliberate
  pattern (`e5f88df1` "disable migrated andromeda containers", `5b4b52b5`
  "migrate paperless to kubernetes"): files kept, imports dropped during the
  k8s migration. Live files scan clean; no dead-file value is shared with a
  live service (aura TMDB literal ≠ k8s `tmdb_api_key` by SHA-256; the
  CF-Access client id appears only in dead `sonarr.nix`; no live references
  to any PENPOT_/MEALIE_/AURA_/HEADSCALE_ key names).
- **Discoveries:** (a) flag (b) is moot — longhorn's `CIFS_USERNAME`
  "61-char literal" is exactly the `${inventory...username}` interpolation
  expression (same source-string-length false positive as NC-10);
  inventory-sourced username, password already templated — no diff.
  (b) aura `Mediux.APIKey` is an empty string — nothing to migrate
  (NC-11's "Mediux Token" was the Jellyfin `MediaServer.Token`).
  (c) mealie.nix has an `OPENAI_API_KEY` literal (21 chars) the audit
  missed — also dead code. (d) headscale.nix is doubly dead: unimported AND
  broken (restartUnits references `compose.mediaserver` while the container
  is declared under `compose.tunnel`; no template mount in volumes).
- **Gate decision (2026-12-25):** user chose option A — neuter in place.
  Options presented: A neuter literals with a marked placeholder (chosen),
  B delete the 5 dead files, C original sops migration (rejected:
  unverifiable — files never eval'd; would deploy unused secret material to
  live hosts).
- **Execution:** literals replaced with
  `"<removed-2026-12-25-security-patch>"` via a value-agnostic script
  (key-name match + count assertions; no secret values printed or
  transited): headscale.nix `client_secret` (1); penpot.nix
  `POSTGRES_PASSWORD`, `PENPOT_SECRET_KEY`, `PENPOT_DATABASE_PASSWORD`,
  `PENPOT_OIDC_CLIENT_SECRET`, `PENPOT_SMTP_PASSWORD` (5); aura.nix
  `MediaServer.Token`, `TMDB.APIKey` (2); mealie.nix `POSTGRES_PASSWORD` ×2
  + `OPENAI_API_KEY` (3); sonarr.nix dead `kuma.bazarr.http.headers`
  CF-Access label line REMOVED (sat on the wrong container — no matching
  `kuma.bazarr.http.url` label anywhere; autokuma consumes static podman
  labels, so no sops placeholder was possible). Non-secrets deliberately
  left: OAuth client IDs (NC-04, accepted), boolean flags, key paths, empty
  Mediux.APIKey.
- **Verification:** literal pattern re-scan over `hosts/` = 0 secret
  literals (only benign param names/booleans/client IDs remain);
  `gitleaks dir hosts/ --redact` = 2 findings, both `OAUTH_CLIENT_ID` in
  dead files = NC-04 (accepted at triage) — all NC-01/02/03/11 fingerprints
  cleared; dry-build `.#andromeda` rc=0 (smoke; dead files are not eval'd).
  No secret values were handled during the pass.
- **Rollback:** `jj abandon` (literals restorable from the parent change;
  history still contains them until RB-1).
- **Findings status:** NC-01/02/03/11 stay OPEN with progress notes —
  working tree clean, but values remain in git history (RB-1) and were
  publicly exposed; rotation (RB-2) for dead services = revoke/delete
  provider-side (PocketID clients for headscale/penpot, TMDB key, CF Access
  service token, SMTP creds); DB passwords die with the services.
- **Status:** verified-closed 2026-12-25, commit pending approval.

### Pass 5 — k3s client-CA rotation (RB-2c item 2; cluster change)
- **Findings:** NC-12 (cluster-admin key part).
- **Owner:** agent executes with human gate (user asked the agent to handle
  item 2); cluster change — hard rule 1 applies.
- **Trigger:** investigation 2026-12-26 (`investigations/item2-cluster-admin-key.md`)
  proved the leaked cluster-admin key is the LIVE admin credential (still
  authenticates as system:masters; valid until 2027-03-27; `origin/main` tip
  still serves it). k3s has no CRL — eviction requires client-CA replacement.
- **Scope:** rotate ONLY the client CA on andromeda (single node, k3s
  v1.36.7+k3s1, sqlite datastore). Server CA / request-header CA / etcd CAs /
  service.key untouched (never leaked) → node token, SA tokens and pod trust
  unaffected.
- **Pre-flight:** maintenance window (inventory nightly 22:00–06:00) or
  immediate with human supervising; consistent backup (stop k3s, `cp -a` data
  dir, start, verify Ready).
- **Steps:** generate fresh self-signed client CA (NOT cross-signed — would
  keep the leaked cert valid) → stage only `client-ca.crt`/`client-ca.key` →
  `k3s certificate rotate-ca --path=…` (`--force` if integrity checks reject) →
  `systemctl restart k3s` → regenerate component leaves via
  `k3s certificate rotate --service …` if fingerprints unchanged → verify
  eviction (meridian kubectl with the current/leaked pair must FAIL) → update
  `dendritic-modules/secrets/kubeconfig-andromeda.sops.yaml` (own gated
  change) → home-manager switch on clients → health checks (nodes Ready,
  longhorn volumes, pods).
- **Verification:** old pair rejected; new pair works from meridian; cluster
  healthy; evidence appended to the investigation file.
- **Rollback:** restore data-dir backup (old CA returns; leaked key valid
  again — residual until retry); `jj abandon` the sops change.
- **Status:** EXECUTED + verified 2026-12-26 (gate: "now, I drive") — see
  `investigations/item2-cluster-admin-key.md` execution record. Eviction
  proven (old pair Unauthorized), new pair live end-to-end from the updated
  sops kubeconfig. Residuals: home-manager switch on clients, pre/post
  backup retention, dawarich/trek deploy + login tests.

## Human runbook checklist

Provider-side and coordinated actions the agent cannot perform. The agent
presents each step; the human executes and confirms; done + date recorded
here and in `findings.json` `status_note`.

| # | Step | Findings | Detail (what, where, order) | Verify after | Done (date) |
|---|------|----------|------------------------------|--------------|-------------|
| RB-1 | History purge + force-push | NC-12, NC-07, NC-02/05 history | `git filter-repo` removing: `.jjconflict-*` paths, `infra/.terranix/`, `k8s/media-stack/{cross-seed,linkwarden}.yaml`, `k8s/linkwarden.nix`, old-layout paths (`machines/`, `hosts/servers/nova/`, `hosts/david/`), and historical versions of the literal-bearing host files; then force-push + collaborator notice. Agent re-derives the exact path list at execution time (fresh `gitleaks git` run or decrypt of `raw.tar.gz.sops`) after passes 2–4 land; planning-time mapping in discovery 3. Take a pre-purge bundle backup first. | `gitleaks git` history re-scan = 0 findings | 2027-01-01 - LOCAL PURGE + FORCE-PUSH DONE + VERIFIED (detail in passes table above); residuals formally accepted at security-patch gate 2027-01-01, NC-12 closed |
| RB-2a | Rotate OIDC client secrets (PocketID) | NC-01, NC-02 + history: dawarich, trek | PocketID provider side (pass-4 rescope): headscale + penpot clients belong to dead services — DELETE those clients at the provider; dawarich + trek are live k8s apps — rotate their client secrets and update the `k8s/secrets.sops.yaml` values. Priority 1 per triage. | login tests for dawarich/trek; headscale/penpot clients confirmed gone | 2026-12-26 — clients deleted; dawarich+trek rotated at PocketID + k8s/secrets.sops.yaml updated by user (verified CHANGED, decrypt OK); cluster deploy + rollout restart done 2026-12-26 (deployed secrets hash-verified == new sops values; pods restarted, Running; PocketID form wired); browser login tests PASSED 2026-12-27 (user-confirmed) |
| RB-2b | Rotate app secrets (working-tree literals) | NC-02, NC-03, NC-11 | Pass-4 rescope: all values belong to dead services — revoke/delete provider-side, no sops updates needed: penpot SECRET_KEY + SMTP creds (simply.com) + DB password (dies with service), aura TMDB key (revoke at TMDB; verified not shared with live k8s tmdb_api_key) + Jellyfin token (dead aura instance), sonarr CF-Access service token (revoke at Cloudflare Zero Trust), mealie DB password + OPENAI_API_KEY (die with service). | provider-side confirm | 2026-12-26 — done: simply.com SMTP creds already deleted; TMDB key already absent; mealie OPENAI key dead; CF Access token reported unusable (not independently verified) |
| RB-2c | Rotate history-only exposures | NC-12 | k8s cluster-admin key (`cluster-adm.nix`), GitHub PAT, Cloudflare API key, linkwarden/cross-seed values (or retire if services are gone), `hosts/david` recyclarr. | re-scan + provider confirm | 2026-12-26 — PATs deleted at GitHub; terranix CF token verified NOT leaked (5275-commit scan, kept); david retired (values dead; code retention at RB-1 gate); cluster-admin key = LIVE → ROTATED via pass 5 on 2026-12-26 (eviction verified); linkwarden/cross-seed not running, no rotation |
| RB-2d | Rotate Storage Box credentials | NC-05 | Hetzner Storage Box main + subaccount passwords (tfstate exposure); update tfvars/sops + `k8s/secrets.yaml` longhorn CIFS key. | restic/longhorn backup test | 2026-12-26 — DECLINED by user (accepted risk; disk-only exposure, see NC-05 note) |
| RB-2e | Not required (evidence-based) | NC-10 | bitmagnet AirVPN WG keys, pocketid encryption key, qui/immich/lldap/paperless/spoolman/obsidian/newt values: templates then and now, absent from repo history — no repo-exposure rotation needed. Re-confirm against a fresh history scan at execution time. | — | 2026-12-26 — confirmed not required |
| RB-2f | Rotate mail account password (MOST URGENT) | NC-12 (rescan) | Live Stalwart mail password (mail.mgrlab.dk, IMAP/SMTP/CalDAV/CardDAV) was printed inline in README.md:262 — working tree scrubbed 2026-12-27 (commit xr a4), ~100 public commits remain. Change michael's account password in the Stalwart admin on aether; update `secrets/thunderbird.sops.yaml` (human edits the value); HM switch on thunderbird clients; verify IMAP+SMTP login, old password rejected. | IMAP/SMTP login with new password | 2026-12-29 — password changed in the Stalwart admin on aether (user); new password verified working on the phone mail client + Thunderbird on meridian after rebuild (user-confirmed); sops value updated in change upmqwxkorzop (value-agnostic diff: only `secrets/thunderbird.sops.yaml`, 3 lines). 2026-12-31 — deploys run on meridian, zenith, aether and andromeda (user-confirmed); zenith thunderbird residual cleared. 2026-12-31 — old-password-rejection test done (user-confirmed): old password rejected. RB-2f COMPLETE |
| RB-2g | Rotate sonarr API key | NC-12 (rescan) | Live sonarr key public on origin/main (285 hits, david/jason files; pod-verified). Rotate in sonarr; update `k8s/secrets.sops.yaml` `sonarr_api_key` + `hosts/andromeda/secrets/secrets.sops.yaml` `SONARR_API_KEY`; update consumers (recyclarr config, prowlarr's sonarr application entry); rollout restart; verify recyclarr sync. | recyclarr sync OK; old key rejected | 2026-12-31 — key rotated in sonarr + both sops values updated (user; agent value-agnostic verify: only `sonarr_api_key` / `SONARR_API_KEY` changed, both decrypt OK; `nix run .#validate` 195/195). Andromeda host consumers verified dead code (unimported) — no host deploy needed. Pending: k8s deploy + recyclarr rollout restart (agent, gated), prowlarr sonarr app entry update (user, prowlarr UI — not declarative), 2026-12-31 — deploy applied (only recyclarr-secret sonarr_api_key changed) + rollout restart done; new key verified against sonarr from the pod (HTTP 200); prowlarr sonarr app entry updated by user (UI). Recyclarr sync check blocked by K8-27 (pass 6, since closed). 2027-01-01 - marked DONE by user (rotation, sops, deploy, new-key verification all complete) |
| RB-2h | Rotate prowlarr API key | NC-12 (rescan) | Live prowlarr key public on origin/main (134 hits, david monitoring; pod-verified). Rotate in prowlarr; update andromeda sops `PROWLARR_API_KEY` + consumers; verify. | old key rejected | 2027-01-01 - IN PROGRESS. Agent investigation: k8s prowlarr has NO declarative API-key wiring (key lives in prowlarr's own DB/config PVC; no k8s secret references it; k8s/secrets.sops.yaml has no prowlarr key). Live consumers are app-side DB values (sonarr/radarr indexer connections etc., updated via each app's UI). The only sops copy is legacy andromeda `PROWLARR_API_KEY`, whose sole consumer (containers/qbit/cross-seed.nix) is commented out in qbit/default.nix - dead code; no podman containers run on andromeda. 2027-01-01 - DONE. User rotated the key in prowlarr UI and added it to k8s/secrets.sops.yaml (prowlarr_api_key; verified = live key via prowlarr API HTTP 200). Agent propagated the new key to all 27 app-side entries (12 radarr + 15 sonarr '(Prowlarr)' indexers) via API PUT (forceSave=true for sonarr ids 19/21 whose pre-save connection test hit tracker 429s). Verified via testall: NO 401s remain; remaining failures are 429 tracker rate-limiting (1337x/EZTV - pre-existing, same as the two indexers failing inside prowlarr) plus one pre-existing category config issue (radarr SubsPlease id 29). Legacy andromeda sops copy deferred to RB-2o. INCIDENT: 6-char prefix of the new key leaked into the session transcript via an API error body that echoes the apikey query param - 26 unknown hex chars remain (brute-force infeasible); recommend a final rotation or explicit risk acceptance. 2027-01-01 - ACCEPTED RISK by user (security-patch gate): no final rotation; prefix-only leak, 26 hex chars unknown, brute-force infeasible |
| RB-2i | Rotate immich DB password | NC-12 (rescan) | Live immich DB password public on origin/main (129 hits; pod-verified; wired via `k8s/immich.nix:78`). Backup DB first, `ALTER USER`, update k8s sops `immich_postgres_password` (+ andromeda legacy copy), restart immich-server; verify immich. | immich login + library OK | 2027-01-01 - IN PROGRESS, agent side DONE. Backup verified complete at /mnt/ssd/immich-backup-pre-rb2i-2027-01-01/immich.sql on andromeda (178,962,661 bytes, footer present, dir 700; first streamed attempt truncated silently - redone via in-pod dump + kubectl cp). User ran ALTER USER + sops update (verified value-agnostic: only immich_postgres_password changed). Agent deployed (only immich-secrets DB_PASSWORD changed) + restarted immich-server AND daemonset immich-ml-nvidia (both consume DB_PASSWORD via commonEnv). Verified: all pods Running, zero auth errors in logs, immich /api/server/ping HTTP 200 pong. 2027-01-01 - residuals DONE (user-confirmed): immich login + library check passed, old password rejected. RB-2i COMPLETE. Legacy andromeda copy deferred to RB-2o |
| RB-2j | Rotate trek encryption key | NC-12 (rescan) | Live trek ENCRYPTION_KEY public on origin/main (50 hits; pod-verified; login test 2026-12-27 ran on this key). Update k8s sops `trek_encryption_key`, redeploy trek. Caveat: data/sessions encrypted with the old key may become unreadable — backup + user decision first; re-run login test after. | trek login OK | 2027-01-01 - RISK ACCEPTED by user (rotation DECLINED): trek data/sessions encrypted with the current key must stay readable, so the compromised key stays in use. Mitigation: RB-1 history purge (already planned/ready) scrubs the key from public history going forward; caveat recorded - repo has been public, so assume the key was already copied; scrubbing does not un-compromise it. Revisit rotation if trek data becomes disposable |
| RB-2k | Rotate newt tunnel secret | NC-12 (rescan) | Live newt secret public on PRs 41/42 (root `k8s.yaml`; pod-verified). New value in k8s sops `newt` + matching pangolin site secret on aether; redeploy newt; verify tunnel up. Coordinate with RB-2l. | tunnel up | 2027-01-01 - IN PROGRESS (combined window with RB-2l, user-chosen). Pre-flight: k8s newt = pangolin site `npjvjb7lh3mgr3n` (secret = k8s sops `newt` -> Secret `newt-secret` -> env NEWT_SECRET, `k8s/newt.nix`); andromeda podman newt is a SEPARATE site `ip881cnfiwkx3g2` with `PANGOLIN_NEWT_SECRET` (not exposed) - unaffected. User rotated the site secret in the pangolin dashboard WITH the "allow already connected devices to stay connected" option - the running pod keeps the old (leaked) secret valid until it restarts, so the `kubectl rollout restart` in the window is the actual eviction step - + updated k8s sops `newt` (agent value-agnostic verify: only `newt` changed, 34 keys both sides, decrypt OK). Pre-window checks green: `nix run .#validate` 195/195; kluctl dry-run diff = ONLY `default/Secret/newt-secret` data.NEWT_SECRET (obfuscated), evidence `reports/raw/rb2kl-dryrun-2027-01-01.txt`. Window (deploy + rollout restart newt + verify tunnel + old-secret rejection test) EXECUTED 2027-01-01 (gate: "Execute full window"). Deploy applied ONLY `default/Secret/newt-secret` (evidence `reports/raw/rb2kl-deploy-2027-01-01.txt`); `kubectl rollout restart deployment/newt` = the eviction step (old pod holding the old secret gone). New pod authenticated with the NEW secret (websocket connected, all TCP proxies started, health checks healthy). Tunnel verified externally: immich `/api/server/ping` = `{"res":"pong"}`, jellyfin backend `/System/Info/Public` HTTP 200, user browser-confirmed jellyfin loads. Old-secret rejection test (throwaway pod, old secret extracted value-agnostically from the parent commit, never printed, pod deleted after): pod NEVER established a session in 3+ min (no websocket/proxy logs, vs seconds for the valid secret); the `Site 5 endpoint changed` lines CONTINUED after pod deletion (live newt hole-punch cycle, not the test pod); pangolin logged no explicit rejection - evidence INDICATIVE, not a clean 401. Recommendation recorded: user may disable the dashboard "allow already connected devices" option for hard eviction. RB-2k DONE |
| RB-2l | Rotate pangolin server secret | NC-12 (rescan) | Live `PANGOLIN_SERVER_SECRET` public on feature branch + PRs 2/3/4 (60 hits). New value in aether sops; restart pangolin; existing sessions logged out (users re-login). Coordinate with RB-2k. | pangolin up; login OK | 2027-01-01 - IN PROGRESS (combined window with RB-2k). Wiring verified: aether sops `PANGOLIN_SERVER_SECRET` -> `config.sops.placeholder.PANGOLIN_SERVER_SECRET` -> pangolin config.yml `server.secret` (`hosts/aether/containers/pangolin/default.nix:212`). User rotated the secret + updated `hosts/aether/secrets/secrets.sops.yaml` (agent value-agnostic verify: only `PANGOLIN_SERVER_SECRET` changed, 17 keys both sides, decrypt OK). `nixos-rebuild dry-build .#aether` rc=0 (activation derivations only). Window (`dply .#aether` + verify dashboard reachable, login works, k8s newt tunnel still up) EXECUTED 2027-01-01 (same gate). `dply .#aether` rc=0 (evidence `reports/raw/rb2l-aether-deploy-2027-01-01.txt`); pangolin/gerbil/traefik back up within seconds; dashboard HTTP 200; tunnel SURVIVED the server-secret rotation (transient 502s during gerbil convergence ~60s, then immich pong + jellyfin backend 200; site tunnels unaffected as expected - site secrets are separate from `server.secret`). Private tailnet-only domains sonarr/prowlarr/longhorn-ui (resolve to 100.96.128.x) time out from meridian and threw cert-retrieval errors ("Malformed UTF-8 data") at the restart - user says they are private, leave them be (out of scope, not treated as a regression of this pass). User residual: dashboard login/re-login test (sessions logged out by design). RB-2l DONE agent-side. 2027-01-01 - RESOLVED, RB-2l FULLY CLOSED: SSO login initially failed after the rotation (PocketID: "The requested OAuth 2.0 Client does not exist"; pangolin logged "Redirecting to login at undefined"). Root cause (user-confirmed): the DASHBOARD server-secret rotation had CLEARED the OIDC client ID + secret from the IdP config. Fix: user re-entered client ID + secret via the dashboard (normal admin login was unaffected throughout); SSO login verified working again. Operational notes recorded in docs/decisions/2027-01-pangolin-server-secret-rotation.md: (a) dashboard rotation clears IdP client credentials - re-enter after rotating; (b) config-edit-only rotation (sops + restart without pangctl re-encryption) leaves DB values undecryptable; (c) aether containers are systemd quadlet-managed (podman-tunnel-*.service) - use systemctl restart, never podman restart. Pre-repair DB backup retained at /containers/pangolin/config/db/db.sqlite.pre-secret-repair-2027-01-01 on aether (delete after verification) |
| RB-2m | Replace paperless DB password | NC-12 (rescan) | Live paperless DB password is a 9-letter dictionary word (pod-verified). Generate a strong value, update k8s sops `paperless_postgres_password` + paperless-database, redeploy; verify. | paperless OK | 2027-01-01 - agent side DONE. Backup at /mnt/ssd/paperless-backup-pre-rb2m-2027-01-01/paperless.sql (andromeda, 6.7MB, footer-verified, dir 700/file 600; dumped inside pod → kubectl cp, per RB-2i lesson). User ran ALTER USER + sops update (value-agnostic verify: only `paperless_postgres_password` changed, 34 keys both sides, decrypt OK). Validate 195/195; dry-run = only paperless-secrets POSTGRES_PASSWORD (obfuscated). Deploy applied; rollout restart of BOTH paperless-database (StatefulSet) and paperless (Deployment) — both consume POSTGRES_PASSWORD via env secretKeyRef. Verified: all 5 pods Running, zero auth errors in logs, HTTP 302 internally + externally via tunnel. User residuals: browser login test + old-password rejection test. 2027-01-01 - residuals DONE (user-confirmed at security-patch gate): login passed, old password rejected. RB-2m COMPLETE |
| RB-2n | Cloudflare dashboard check | NC-12 (rescan) | Historical nova CF DNS token + CF API key are public (main + feature/PRs) but match nothing current — check the CF dashboard and revoke if still present. | tokens absent/revoked | 2027-01-01 - DONE + VERIFIED. Investigation: decrypted the pre-purge nova-era sops `CLOUDFLARE_GLOBAL_API_KEY` — prefix `3934e36362a4e` MATCHED the dashboard's current global key (`3934e3...`), confirming the leaked Global API Key was still active. No API tokens existed at CF. User rotated the Global API Key via the dashboard. Agent verified: old key → HTTP 403 against `api.cloudflare.com/client/v4/user` (rejected). No live service used this key (current terranix CF integration uses a separate scoped token, verified not leaked in RB-2c) — zero service impact |
| RB-2o | Legacy sops cleanup | NC-12 (rescan) | Public-but-not-live andromeda sops values (`BAZARR_API_KEY`, `AUTHENTIK_SECRET_KEY`, other dead-podman keys): rotate or remove during cleanup. | — | 2027-01-01 - agent side DONE, pending deploy gate. Removed 26 dead keys from `hosts/andromeda/secrets/secrets.sops.yaml` + 24 declarations from `secrets/default.nix`; deleted `attic.sops.env` + ATTIC declaration (user-approved). KEPT live: PANGOLIN_NEWT_SECRET, NCPS_SECRET_KEY, AIRVPN_WIREGUARD_* (live via k8s/qbittorrent.nix:119 hostPath → host-rendered WIREGUARD_AIRVPN_CONF; user question caught this). Value-agnostic verify OK (4 kept values hash-identical, decrypt OK); validate 195/195; dry-build rc=0 (pre-existing HM-unit note identical on baseline); nix eval sops.secrets = 4 legacy keys only. Evidence: investigations/rb2o-legacy-sops-cleanup.md. 2027-01-01 DEPLOYED + VERIFIED: dply .#andromeda OK (23:15); /run/secrets = 4 kept legacy keys + other-scope only; WIREGUARD_AIRVPN_CONF re-rendered identical; newt/searxng/ncps/qbittorrent all healthy, zero restarts. RB-2o CLOSED |
| RB-3 | Relocate tfstate outside repo | NC-05 | Move `infra/.terranix/*/terraform.tfstate*` to a local path outside the repo; remote backend optional — tfstate contains plaintext credentials wherever it lives. Update `infra/` docs/scripts accordingly. | `tofu plan` runs from new location | — (pending; remains the mitigation for the disk-only tfstate exposure) |

## Project handoffs

None in Phase 0. (Guest-VLAN segmentation, Cilium migration, etc. belong to
later phases.)

## Progress log

- 2026-12-25 — plan drafted (DRAFT). Planning investigations completed on the
  main line: NC-10 false-positive verification (comprehensive k8s scan:
  27 templates, 0 secret literals), history-exposure mapping
  (gitleaks-history.json, since archived to `raw.tar.gz.sops`), tracked-junk
  confirmation (8 stage files, stub flake.lock, 13 .terranix files),
  flake.nix tack-pin check, literal re-verification (redacted). User
  consolidated the audit workspace line into main (triage + lessons commits);
  base line = `/etc/nixos`.
- 2026-12-25 — plan gate: APPROVED with both scope flags ("Approve + both
  flags"): flag (a) `k8s/secrets.yaml` rename added to pass 3; flag (b)
  longhorn `CIFS_USERNAME` template migration added to pass 4.
- 2026-12-25 — pass 1 (NC-10 investigation & closure): re-ran the
  classification scan on the main line (27 templates, 5 non-template
  non-secrets, 0 missing key refs); evidence written to
  `docs/security/2026-12-25/investigations/nc-10-verification.md`; NC-10
  closed in `findings.json` with status_note + evidence path
  (by_status: 81 open / 10 accepted / 10 closed). Committed as
  673f7a094c47 (docs(security): close NC-10 as not-a-finding).
- 2026-12-25 — pass 2 (untrack junk + ignore rules): `.gitignore` gained
  `.jjconflict-*`, `/flake.lock` and root stage-dir ignores; 22 paths
  untracked via `jj file untrack` (8 stage files, stub `flake.lock`, 13
  `infra/.terranix` files; all remain on disk). Verified: `jj file list`
  0 matches; `nixos-rebuild dry-build .#meridian` rc=0; toplevel drvPath
  evals. NC-21 closed; NC-07/NC-05 stay open with progress notes
  (history purge RB-1, tfstate relocation RB-3, rotation RB-2d).
  by_status: 80 open / 10 accepted / 11 closed. Committed as
  yywvwmprmmxl (docs(security): untrack junk, add ignore rules).
- 2026-12-25 — pass 3 (sops file renames, NC-09 + flag a + gate-approved
  extension): six renames + reference updates as detailed above; all
  verifications green (sops decrypt rc=0 ×6, creation_rules match with
  unchanged key coverage, dry-build `.#meridian`/`.#andromeda`/`.#aether`
  rc=0, `nix build .#k8s-manifests` rc=0). NC-09 closed; by_status: 79 open /
  10 accepted / 12 closed. Committed as a05935107773
  (docs(security): rename sops files to .sops.* convention).
- 2026-12-25 — pass 4 RE-PLANNED at gate: investigation showed all
  literal-bearing files are dead code (unimported since the k8s migration;
  services run on k8s or nowhere; live files clean; no value shared with a
  live service). Flag (b) moot (inventory interpolation, not a literal);
  aura Mediux.APIKey empty; mealie OPENAI_API_KEY literal found (audit
  missed it); headscale.nix unimported AND broken. User chose option A
  (neuter in place). Executed: 11 literals replaced with
  "<removed-2026-12-25-security-patch>" + sonarr's dead CF-Access label
  line removed; value-agnostic script, no secret values handled. Verified:
  literal re-scan = 0, gitleaks = only 2 accepted NC-04 OAUTH_CLIENT_ID
  findings, dry-build .#andromeda rc=0. NC-01/02/03/11 stay open with
  progress notes (RB-1 history purge + RB-2 provider-side revocation).
  RB-2a/RB-2b runbook rescoped to dead-service rotation. Committed as
  fa40149b20f0 (docs(security): remove plaintext literals from dead
  modules).
- 2026-12-25 — RB-1 package prepared (investigations/rb1-history-purge-package.md):
  fresh full-ref gitleaks scan (4121 findings / 92 paths / 4479 commits),
  per-remote-branch public-exposure map (GitHub PAT, cluster-admin key,
  Cloudflare key, david recyclarr values PUBLIC - urgent RB-2c rotation
  first; media-stack/.jjconflict/audit-raw local-only), topology check
  (local line 23 commits ahead of main; DO NOT push before purge),
  infra/.terranix verified absent from all ref history (NC-05 history
  part likely non-issue), filter-repo + jj-colocated risk notes and a
  mandatory mirror-rehearsal runbook. Awaiting human execution; open
  decisions listed in the package §7.
- 2026-12-26 — RB-2 rotation round (user-executed provider side, agent-verified):
  item 1 GitHub PATs deleted at GitHub (current gh tokens are local OAuth
  tokens in env/keyring, not repo-exposed); item 2 cluster-admin key
  INVESTIGATED by agent (read-only, ssh andromeda): the leaked key is the LIVE
  admin credential (sops cert DER-identical to the leaked April cert; kubectl
  from meridian with that pair succeeded; valid until 2027-03-27; origin/main
  tip still serves client-key-data) — evidence + client-CA rotation plan in
  investigations/item2-cluster-admin-key.md, drafted as pass 5, pending gate;
  item 3 terranix cloudflare_api_token verified NOT in any of 5275 commits
  (fixed-string scan over all refs, value never printed) — user keeps it;
  item 4 david retired (recyclarr values dead; code retention to be settled at
  the RB-1 §7 gate — hosts/david/** is currently a purge candidate); item 5
  PocketID headscale+penpot clients deleted; item 6 dawarich+trek secrets
  rotated at PocketID and k8s/secrets.sops.yaml updated by user (verified
  CHANGED vs committed, sops decrypt OK; cluster deploy + login tests pending,
  gated); item 7 simply.com SMTP creds already deleted; item 8 TMDB key already
  absent; item 9 CF Access service token reported unusable (not independently
  verified); item 10 mealie OPENAI key dead; item 11 Storage Box rotation
  DECLINED by user (accepted risk; corrected on record: tfstates are in no git
  history, exposure is local-disk plaintext — RB-3 remains the mitigation);
  item 12 linkwarden/cross-seed no longer run — no rotation; user extracts
  linkwarden links BEFORE the RB-1 purge. Bookkeeping (this log, findings.json
  notes, investigation file) prepared as one change together with the user's
  k8s/secrets.sops.yaml edit — committed as 104918a394d4.
- 2026-12-26 — pass 5 EXECUTED (gate: "now, I drive"): pre-rotation backup
  (48M, /mnt/ssd/k3s-backup-pre-ca-rotate-2026-12-26, 700); new self-signed
  client CA (CN k3s-client-ca@1798311322, not cross-signed); rotate-ca
  rejected without --force (error 30392, no changes), succeeded with --force
  ("certificates saved to datastore"); restart → node Ready ~5s, all
  client-CA leaf certs auto-regenerated; EVICTION VERIFIED (meridian kubectl
  with old/leaked pair → Unauthorized); sops kubeconfig updated with the new
  admin pair (editor mechanism, recipients preserved, temp files shredded)
  and verified end-to-end (new pair → andromeda Ready); post-rotation backup
  (292K, ...-post-ca-rotate-2026-12-26, 700). 25 stuck pods pre-date the
  rotation (ages 51d/43-45h/2d14h — pre-existing drift, K8-08). Full record:
  investigations/item2-cluster-admin-key.md. Sops update + records committed as 30e2a1d2746f.
- 2026-12-26 — meridian cutover: nixos-rebuild switch (dry-build clean,
  only activation derivations) re-rendered the kubeconfig template; the
  stale ~/.kube/config (old leaked pair, single "default" entry) shadowed
  the template — removed and shredded with user approval; default kubectl
  now works via the template. OTHER MACHINES may have the same stale
  ~/.kube/config — same cleanup needed at their next switch.
- 2026-12-26 — dawarich/trek deploy (bundled with pass 5): nix run .#validate
  clean (195/195); dry-run diff showed ONLY the two OIDC_CLIENT_SECRET
  changes; deploy applied (--yes after an EOF-aborted prompt attempt, nothing
  applied on the abort); deployed secret values hash-verified == new sops
  values; rollout restart of both app deployments (env-based secretKeyRef —
  old pods held the old secret); new pods Running; sign-in page form posts
  to /users/auth/openid_connect (omniauth 2.x POST-only, GET 404 expected).
  Browser login tests (token exchange with the new client secrets) pending
  user confirmation.
- 2026-12-27 — dawarich/trek browser login tests PASSED (user-confirmed):
  RB-2a OIDC client-secret rotation verified end-to-end.
- 2026-12-27 — pre-RB-1 rescan (investigations/rb1-rescan-2026-12-27.md):
  topology corrected (origin/main = 0bdaf8f; local line 34 commits ahead,
  unpushed, diff-clean; the package's "line was pushed" note was wrong; 20
  public PR heads newly in scope). Definitive pickaxe of all 74 current sops
  values over 758 public commits verified 8 LIVE credentials publicly exposed
  (sonarr/prowlarr/immich/trek on origin/main; newt on PRs 41/42; pangolin
  server secret on feature + PRs 2/3/4; paperless weak dictionary-word
  password; mail password inline in README.md:262) plus 2 public-but-not-live
  legacy values; K3S_ANDROMEDA_CA resolved as false positive (public server
  CA cert; pass 5 sound). New rotation runbook items RB-2f..RB-2o added
  (urgency order: RB-2f mail password first). README.md:262 scrubbed in the
  working tree (value-agnostic edit; verified 0 occurrences tree-wide;
  dry-build .#meridian rc=0), committed as xr a4
  (docs(security): scrub mail password from README).
- 2026-12-26 — RB-1 §7 decisions SETTLED with the human (security-patch
  session): (1) dead-kept files → SCRUB values (human overrode agent's
  purge+re-add recommendation; scrub list must be built by key-name
  extraction across all historical versions, not gitleaks alone); (2)
  cluster-adm.nix → exact-value patterns; (3) skill-guide markdown → SKIP;
  (4) push NONE of the 4 local-only task bookmarks; machines with checkouts
  = meridian, zenith; (5) timing = no rush. Re-verified state: local main ==
  origin/main (don't-push warning moot); reports/raw/ only in local
  refs/jj/keep/*, never on origin; public exposure map still accurate; all
  §3 rotations done. Package updated (investigations/rb1-history-purge-package.md
  §7 Decisions record). RB-1 ready for human execution at convenience.
- 2026-12-29 — RB-2f EXECUTED (user runbook item): mail account password
  changed in the Stalwart admin on aether; new password verified working on
  the phone mail client and on Thunderbird/meridian after rebuild
  (user-confirmed). Sops value updated by the user in change upmqwxkorzop
  (value-agnostic diff verified: only
  secrets/thunderbird.sops.yaml, 3 lines changed; no values handled by the
  agent). Residuals: old-password-rejection test and the zenith switch
  (zenith still imports the thunderbird modules with the old value) —
  pending, user-side. Bookkeeping rides in this change; NC-12 stays open
  (RB-1 purge + RB-2g..RB-2o remaining).
- 2026-12-31 — RB-2f fleet deploy done (user-confirmed): deploys ran on
  meridian, zenith, aether and andromeda; the zenith thunderbird residual
  (old sops value) is cleared. Old-password-rejection test also done
  (user-confirmed): old password rejected. RB-2f COMPLETE. Next runbook
  item: RB-2g (sonarr API key).
- 2026-12-31 — RB-2g IN PROGRESS: sonarr API key rotated in sonarr and both
  sops values updated by the user (k8s/secrets.sops.yaml sonarr_api_key +
  hosts/andromeda/secrets/secrets.sops.yaml SONARR_API_KEY). Agent
  value-agnostic verification: only those two keys changed, both files
  decrypt OK, `nix run .#validate` 195/195 clean. Consumer map: k8s
  recyclarr consumes the key via the recyclarr-secret template (covered by
  deploy + rollout restart); k8s prowlarr's sonarr application entry lives
  in prowlarr's own DB (user updates in UI); andromeda host consumers
  (sonarr/recyclarr/cross-seed/title-card-maker/prefetcher.nix) verified
  dead code — containers/default.nix imports only newt/qbit/searxng. Sops
  changes + this bookkeeping committed together; deploy + verification
  gated separately.
- 2026-12-31 — RB-2g deploy + verification: `nix run .#deploy -- --yes`
  applied (diff showed ONLY recyclarr-secret data.sonarr_api_key, obfuscated;
  first attempt EOF-aborted at the prompt, nothing applied); rollout restart
  recyclarr done; new key verified against sonarr from the pod (HTTP 200,
  value never printed). Prowlarr sonarr app entry updated by user (UI).
  Old-key rejection test still user-side. SIDE FINDING filed as K8-27:
  recyclarr's @daily sync has been silently failing since 2026-06-09 —
  container uid 1000 vs root-owned hostPath /mnt/ssd/appdata/recyclarr/config
  (andromeda), trash-guides git cache unwritable. Fix drafted as pass 6:
  root initContainer `chown -R 1000:0 /config` in k8s/recyclarr.nix
  (idempotent, runs every pod start; image's busybox chown verified
  present; `nix run .#validate` 195/195; rendered manifest confirmed).
- 2026-12-31 — pass 6 VERIFIED: initContainer exit 0, hostPath ownership now
  uid 1000 (michael:root on andromeda), recyclarr sync proceeds past the
  git provider init to config validation. Validation then surfaced
  pre-existing invalid media_naming keys (radarr folder=jellyfin,
  movie.standard=anime-jellyfin; sonarr series=jellyfin) - masked since
  2026-06 by the permission bug. Pass 7 drafted: recyclarr 8.8.1 -> 9.4.0
  (v9 = server mode; CRON_SCHEDULE -> settings.yml; RECYCLARR_API_KEY
  required; invalid config stops the server). Human decision: keep the
  invalid media_naming keys so v9 fails closed and NO syncs run (avoids
  applying ~7 months of guide drift by accident); naming key fix deferred
  to pass 8. Human library convention: imdb for movies, tvdb for
  shows/anime. Pre-flight verified: CPU sse4_2+popcnt on andromeda, no
  legacy cache/repo folders in the config hostPath, ghcr tag 9.4.0 exists.
  Diff APPROVED; awaiting recyclarr_api_key (>=32 chars) in
  k8s/secrets.sops.yaml (human edit) before validate/commit/deploy.
- 2026-12-31 — pass 7 EXECUTED + verified: recyclarr 9.4.0 deployed; server
  started (contrary to the upgrade guide's "invalid config stops the server",
  instance-level errors only leave instances out of syncs). Fail-closed
  achieved via a different mechanism than planned: v9 keys instances by name
  GLOBALLY, so radarr `main` + sonarr `main` collided
  (duplicateInstanceName) and both instances are leftOut - no syncs run at
  the midnight schedule. Settings.yml schedule loaded correctly (next
  occurrence 2027-01-02 00:00 Europe/Copenhagen). INCIDENT: the agent
  leaked the first RECYCLARR_API_KEY into the session transcript during an
  API query (shell expanded the variable before the redaction sed ran);
  human rotated the key (verified: current value differs from the leaked
  one, 64 chars, committed by human). The running pod still holds the old
  key in env until the pass-8 deploy picks up the rotated sops value;
  exposure limited to cluster-internal pod IP (no Service publishes 7982).
  Pass 8 drafted per human approval: unique instance names (radarr `movies`,
  sonarr `shows`) + naming keys per library convention (radarr folder +
  movie.standard = jellyfin-imdb; sonarr series = jellyfin-tvdb; season/
  episodes stay default), keys verified against v9.4.0 `list naming`.
  Preview will be shown to the human before the midnight scheduled sync.
- 2027-01-01 — pass 8 EXECUTED + verified, K8-27 CLOSED: instance renames
  (radarr `movies`, sonarr `shows`) + naming keys (jellyfin-imdb radarr
  folder/standard, jellyfin-tvdb sonarr series) deployed. Learned: subPath
  ConfigMap mounts and secretKeyRef env do NOT update without a pod restart
  (deploy alone left the old config + old leaked API key running; needed
  kubectl rollout restart). After restart: both instances status=valid via
  the v9 API (query authenticated with the ROTATED key, proving the new
  sops value is live). Preview showed 66 creates + 55 updates (guide drift
  since June) + naming format changes; human reviewed and chose "apply
  now"; manual `recyclarr sync` applied cleanly (movies: 61 CF / 2
  profiles / 14 sizes / 1 naming; shows: 40 CF / 2 profiles / 4 naming; all
  ok). Evidence: reports/raw/recyclarr-sync-preview-2027-01-01.txt +
  reports/raw/recyclarr-sync-apply-2027-01-01.txt (gitignored). Nightly
  schedule (0 0 * * * Europe/Copenhagen) now runs incremental syncs.
  by_status: 79 open / 10 accepted / 13 closed.
- 2027-01-01 - RB-2g marked DONE by user (sonarr API key rotation complete:
  key rotated in sonarr, both sops values updated, k8s deploy + rollout
  restart done, new key verified against sonarr HTTP 200 from the recyclarr
  pod, prowlarr sonarr app entry updated by user). RB-2h (prowlarr API key)
  started: investigation shows the live key is only in prowlarr's own DB
  (no declarative wiring, no k8s sops key); consumers are app-side DB values;
  the legacy andromeda sops PROWLARR_API_KEY feeds only dead code
  (cross-seed.nix commented out) - deferred to RB-2o. Checklist presented to
  user; awaiting rotation.
- 2027-01-01 - RB-2h DONE (prowlarr API key): user rotated in prowlarr UI +
  added prowlarr_api_key to k8s/secrets.sops.yaml (verified live via API).
  Agent updated all 27 app-side '(Prowlarr)' indexer entries (12 radarr +
  15 sonarr) via API PUT with the new key; sonarr ids 19/21 needed
  forceSave=true because sonarr tests the connection before saving and
  prowlarr's 1337x/EZTV torznab endpoints return 429 (tracker rate
  limiting - pre-existing, unrelated to the rotation). Verified via
  testall: zero 401s remain; residual failures are 429s (tracker rate
  limits) + radarr SubsPlease category config (pre-existing). LESSONS:
  (1) *arr GET APIs MASK apiKey field values (8-char placeholder) - never
  verify stored keys via GET comparison; use testall/logs; (2) *arr PUT
  validates the connection before saving unless ?forceSave=true; (3) API
  error bodies can echo apikey query params - second redaction incident
  (6-char prefix of the new prowlarr key in transcript; 26 hex chars
  unknown; recommend final rotation or risk acceptance). Also learned the
  andromeda legacy PROWLARR_API_KEY was never the live key (dead-code
  value) - radarr/sonarr entries held the leaked history key instead.
- 2027-01-01 - RB-2i agent side done (immich DB password): backup at
  /mnt/ssd/immich-backup-pre-rb2i-2027-01-01/immich.sql (andromeda, 171MB,
  footer-verified; LESSON: streaming pg_dump through kubectl exec stdout
  truncates silently on websocket EOF - dump inside the pod to a file,
  verify footer, then kubectl cp out). User ran ALTER USER + sops update;
  agent deployed (only immich-secrets changed) + restarted immich-server
  and daemonset immich-ml-nvidia (both consume DB_PASSWORD via commonEnv;
  the ML workload is a DaemonSet, not a Deployment). Verified: pods
  Running, no auth errors, /api/server/ping HTTP 200. User residuals:
  login + library check, old-password rejection test.
- 2027-01-01 - RB-2j decision: user ACCEPTS THE RISK on the trek encryption
  key (rotation declined to keep encrypted data/sessions readable). RB-1
  history purge (ready, awaiting human execution) will scrub the key from
  public history; caveat recorded that a public repo means the key must be
  assumed already copied - scrub limits future exposure only. RB-2j closed
  as accepted-risk; NC-12 stays open for remaining items.
- 2027-01-01 - RB-1 local purge executed (agent-driven, gated; user approved real run after mirror rehearsal). Pre-flight: public scan 52 findings (unchanged), full local 4121/4613, working tree 3 known, unpushed line 0 findings. Backup: ~/nixos-pre-purge.bundle (36MB, 600) + ~/nixos-jj-backup-2027-01-01. Rehearsal on /tmp mirror validated: filter-repo does NOT rewrite refs/jj/keep/* (5000 refs) - must delete + reflog expire + gc after; base64-encoded admin key (gitleaks decoded:base64 tag) needed dedicated pattern (1 distinct token across 150 commits); patterns built from gitleaks non-redacted scan + key-name walk + current sops values, excluding values present in current tree (protects public-by-design client IDs, age public keys, and common words like the paperless dictionary password from destructive scrubbing). Added secrets/sonarr-api-key.txt to path purge (rescan finding, not in original package). Real run: 5479 commits rewritten; jj working-copy commit GC'd -> recovered via jj git init re-init (oplog reset, cosmetic; broken .jj preserved at ~/jj-broken-post-purge-2027-01-01); main advanced to rewritten tip 023d20e2 (20 unpushed commits intact via commit-map); pr/* local ref copies deleted. Verification: fresh full scan 6 residuals (all public-by-design), dry-build rc=0. /tmp secret material shredded. Force-push remains a separate gate.
- 2027-01-01 - RB-1 force-push executed + fresh-clone verified. 6 branches pushed (jj track + bookmark-set conflict resolution needed post-reinit; push applied despite GitHub rename notice to MasterMidi/nixos-config). Fresh public clone: pushed branches 0 old-path commits; residuals only from (a) 18 PR refs (accepted) and (b) remote task/configure-local-nix-build-cache branch left at pre-purge history b122d07 (user informed it exposes GitHub PAT/cluster-admin key/CF keys/david secrets publicly, chose leave-as-is - accepted residual, revisit recommended). ncps remote deletion skipped (jj --deleted stuck post-reinit; plain git push exception declined by user). Remote URL still points at old repo name locally.
- 2027-01-01 - RB-2i marked COMPLETE (user-confirmed residuals: immich login + library check passed, old password rejected).
- 2027-01-01 - RB-2k + RB-2l started as a COMBINED window (user gate: "Combined window"). Pre-flight (read-only): k8s newt = pangolin site npjvjb7lh3mgr3n via k8s sops `newt` -> newt-secret -> NEWT_SECRET env; andromeda podman newt = separate site ip881cnfiwkx3g2 (PANGOLIN_NEWT_SECRET, not exposed, unaffected); pangolin server secret = aether sops PANGOLIN_SERVER_SECRET -> sops placeholder -> config.yml server.secret (hosts/aether/containers/pangolin/default.nix:212). User executed provider side: rotated the newt site secret in the pangolin dashboard (WITH "allow already connected devices to stay connected" - running pod keeps the old leaked secret valid until restart; the window's rollout restart is the eviction step) + rotated PANGOLIN_SERVER_SECRET, and updated both sops files. Agent value-agnostic verification: only `newt` changed in k8s/secrets.sops.yaml (34 keys both sides) and only PANGOLIN_SERVER_SECRET in hosts/aether/secrets/secrets.sops.yaml (17 keys both sides); both decrypt OK. Pre-window checks green: `nix run .#validate` 195/195; kluctl dry-run diff = ONLY default/Secret/newt-secret data.NEWT_SECRET (obfuscated; evidence reports/raw/rb2kl-dryrun-2027-01-01.txt); `nixos-rebuild dry-build .#aether` rc=0 (activation derivations only). Baseline before window: newt pod Running (7d20h), pangolin container Up 28h. Window pending human gate: deploy + rollout restart newt + dply .#aether + verify (tunnel up, dashboard reachable, login works, old-secret rejection test).
- 2027-01-01 - RB-2k + RB-2l window EXECUTED (gate: "Execute full window"). k8s deploy applied only default/Secret/newt-secret; rollout restart newt done (eviction step - the dashboard "stay connected" option kept the old secret valid on the old pod until this restart). New pod authenticated with the new secret; tunnel verified externally (immich pong, jellyfin backend 200, user browser-confirmed jellyfin). dply .#aether rc=0; pangolin stack back up in seconds; dashboard 200; tunnel survived the server-secret rotation after ~60s of transient 502s (gerbil convergence). Old-secret rejection test: throwaway pod with the old secret (extracted value-agnostically, never printed, deleted after) never established a session in 3+ min; endpoint-change log lines continued after its deletion (live newt hole-punch cycle); pangolin logged no explicit rejection - recorded as INDICATIVE evidence, with a recommendation that the user may disable the dashboard "allow already connected devices" option for hard eviction. Private tailnet-only domains (sonarr/prowlarr/longhorn-ui) time out from meridian + threw cert errors at the restart; user: private, leave them be - out of scope. Evidence: reports/raw/rb2kl-dryrun-2027-01-01.txt, rb2kl-deploy-2027-01-01.txt, rb2l-aether-deploy-2027-01-01.txt. User residuals: pangolin dashboard login/re-login test. RB-2k DONE; RB-2l DONE agent-side.
- 2027-01-01 - RB-2l SSO breakage diagnosed + resolved. Symptom: dashboard SSO login failed with PocketID "The requested OAuth 2.0 Client does not exist"; pangolin logged "Redirecting to login at undefined" - the IdP config no longer decrypted under the live server secret. Agent attempted the documented repair (pangctl rotate-server-secret --force, old->new re-encryption) after a fresh sqlite backup; it ABORTED on certificate 1 (mgrlab.dk) with "Malformed UTF-8 data" - the certs did not decrypt with the old sops value either. DB integrity verified (quick_check ok); probe copies shredded. Agent operational error: used `podman restart` on the quadlet-managed container (conflicts with systemd; stack auto-recovered via podman-tunnel-*.service, tunnel verified healthy after ~60s convergence). Root cause finally user-confirmed: the DASHBOARD server-secret rotation had cleared the OIDC client ID + secret from the IdP config. User re-entered both via the dashboard (admin login unaffected throughout); SSO login VERIFIED WORKING. RB-2l FULLY CLOSED. Lessons recorded in docs/decisions/2027-01-pangolin-server-secret-rotation.md. Pre-repair DB backup on aether pending deletion after verification.
- 2027-01-01 - RB-2m agent side DONE (paperless DB password): backup at /mnt/ssd/paperless-backup-pre-rb2m-2027-01-01/paperless.sql (andromeda, 6,719,394 bytes, footer-verified, dir 700/file 600; pg_dump inside the pod → kubectl cp → scp, temp files cleaned). Wiring: `paperless_postgres_password` → Secret `paperless-secrets` key POSTGRES_PASSWORD → consumed by BOTH paperless-database StatefulSet (env POSTGRES_PASSWORD, initdb-only) and paperless Deployment (env PAPERLESS_DBPASS, live credential). No legacy andromeda sops copy. User ran ALTER USER + sops update (value-agnostic verify: only paperless_postgres_password changed, 34 keys both sides, decrypt OK). Validate 195/195; kluctl dry-run = only paperless/Secret/paperless-secrets data.POSTGRES_PASSWORD (obfuscated). Deploy applied; rollout restart of BOTH paperless-database and paperless (env secretKeyRef needs pod restart). Verified: all 5 pods Running, zero auth errors in logs (init-db-wait retried during postgres startup then connected), HTTP 302 internally + externally via tunnel. User residuals: browser login test + old-password rejection test.
- 2027-01-01 - RB-2n DONE + VERIFIED (Cloudflare Global API Key rotation): investigation decrypted the pre-purge nova-era sops `CLOUDFLARE_GLOBAL_API_KEY` from commit 5d502d5 (`hosts/aether/secrets/secrets.sops.yaml`) — prefix `3934e36362a4e` MATCHED the dashboard's current global key, confirming the leaked key was still active. No API tokens existed at CF. User rotated the Global API Key via the dashboard. Agent verified old key → HTTP 403 against `api.cloudflare.com/client/v4/user`. No live service used this key (current terranix CF integration uses a separate scoped token, verified not leaked in RB-2c) — zero service impact. LESSON: sops-encrypted values copied forward across commits retain the same ciphertext+IV — the "renew cloudflare api key" commit (9d01d30) was the initial sops addition, not an actual rotation; always decrypt and compare prefixes when verifying rotation status of historical exposures
- 2027-01-01 - RB-2o agent side DONE (legacy andromeda sops cleanup), pending
  deploy gate. Investigation (investigations/rb2o-legacy-sops-cleanup.md):
  live import chain on andromeda = containers/default.nix imports ONLY
  newt.nix + qbit/qbit.nix + searxng.nix; running podman containers =
  mediaserver-newt + mediaserver-searxng only; ncps.service active. User
  gate decisions: remove all 26 clear-dead keys, remove ATTIC key + file,
  agent edits sops. USER QUESTION caught a live dependency: k8s/qbittorrent.nix:119
  mounts hostPath /var/run/secrets/rendered/WIREGUARD_AIRVPN_CONF (rendered on
  andromeda by the qbit.nix sops template) into the k8s qbittorrent pod Running
  on andromeda - so AIRVPN_WIREGUARD_* keys + template are LIVE and were KEPT.
  LESSON: k8s hostPath mounts into host-rendered sops templates create live
  dependencies on otherwise-dead host config; grep k8s/ for /run/secrets
  hostPaths before classifying host sops keys as dead. Execution: sops
  in-place edit via EDITOR script (metadata/key groups preserved) removed 26
  keys; value-agnostic verify: 4 kept values sha256-identical pre/post,
  decrypt OK, key list = exactly the 4 live keys. default.nix: 24 declaration
  blocks removed (regex, each matched exactly once), nixfmt run; attic.sops.env
  deleted. Verification: jj st snapshot; nix run .#validate 195/195;
  nixos-rebuild dry-build .#andromeda rc=0 - the "don't know how to build
  ...unit-home-manager-michael.service" note is PRE-EXISTING (identical path
  on a baseline workspace at the parent commit; build plans differ only as
  expected from the sops change). nix eval sops.secrets = 4 legacy keys +
  other-scope keys (K3S_*, NIX_BUILDER_*, TAILSCALE_KEY, USER_MICHAEL_*).
  Bookkeeping: findings.json NC-12 status_note + this log + RB-2o row updated
  in the same change. Deploy (dply .#andromeda) + post-deploy verification
  (/run/secrets no longer lists removed keys; newt/ncps/searxng/qbittorrent
  healthy) pending human gate. Side observation for a future k8s sops pass:
  k8s sops keys airvpn_qbittorrent_wg_* appear unreferenced (pod uses the
  hostPath file instead).
- 2027-01-01 - RB-2o DEPLOYED + VERIFIED + CLOSED. dply .#andromeda succeeded
  at 23:15 (deploy-rs magic rollback armed, not needed). Post-deploy checks:
  /run/secrets now lists only AIRVPN_WIREGUARD_PRIVATE_KEY/
  AIRVPN_WIREGUARD_PRESHARED_KEY/PANGOLIN_NEWT_SECRET/NCPS_SECRET_KEY plus
  other-scope keys (K3S_ANDROMEDA_*, NIX_BUILDER_SSH_KEY, TAILSCALE_KEY,
  USER_MICHAEL_SSH_KEY*) - all 24 removed keys + ATTIC_SECRET_BASE64 gone;
  /run/secrets/rendered/WIREGUARD_AIRVPN_CONF re-rendered at 23:15, identical
  393 bytes (k8s qbittorrent hostPath dependency intact); podman: newt +
  searxng Up 7d (no restarts); ncps.service active; k8s qbittorrent pod
  Running 1/1 on andromeda, 0 restarts; k8s newt pod Running. Commit xu 39
  (docs(security): RB-2o legacy sops cleanup). Remaining RB items: RB-3
  (tfstate relocation) + accepted residuals (18 PR refs, stale remote branch).

- 2027-01-01 - security-patch continuation, BOOKKEEPING-ONLY gate (user
  dispositions recorded): (1) RB-1 residuals FORMALLY ACCEPTED - 18 GitHub PR
  refs retain pre-purge commits and remote branch
  task/configure-local-nix-build-cache was left at pre-purge history; all
  exposed values are dead or rotated (GitHub PATs deleted, cluster-admin key
  rotated via pass 5, CF Global API Key rotated via RB-2n, david values dead),
  so residual exposure is historical material only - NC-12 CLOSED in
  findings.json + triage.md. (2) RB-2m COMPLETE (user-confirmed: paperless
  browser login passed, old password rejected). (3) RB-2h redaction incident
  ACCEPTED AS RISK (no final prowlarr rotation; 6-char prefix leaked, 26 hex
  chars unknown). DATE CORRECTION: the two RB-2o entries previously dated
  2027-01-02 were misdated - committer timestamps confirm RB-2m/2n/2o all
  landed 2027-01-01 (22:46-23:20); dates corrected here, in the runbook table
  and in findings.json. by_status now 78 open / 10 accepted / 14 closed.
  Remaining open work: RB-3 (tfstate relocation, unscheduled human runbook
  item), cleanup residuals (zenith checkout re-clone/hard-reset, remote URL
  update to nixos-config, pangolin pre-repair DB backup deletion on aether,
  stale ~/.kube/config on machines other than meridian), and the Phase 1+
  findings. Bookkeeping rides in this change, human-approved at the diff gate.

---

## Run 2 (2027-01-01) — scope: RB-3 + cleanup residuals

Scope gate 2027-01-01 (user-selected): RB-3 tfstate relocation + cleanup
residuals. Investigation performed read-only 2027-01-01 ~22:45-22:50 UTC.

### Investigation findings (verified)

1. **RB-3 mechanics**: terranix workdirs are declared in `infra/default.nix`
   (`workdir = "infra/.terranix/<name>"` at lines 15, 39, 63 for cloudflare-dns,
   hcloud-aether, hcloud-storage-box). Relocation = repo diff (workdir paths +
   `infra/README.md` references at lines 33, 103, 140, 157, 263) + moving the
   directories on disk. Current state on disk: cloudflare-dns tfstate 92K +
   backup 88K, hcloud-aether 8K, hcloud-storage-box 8K + backup 4K. All
   git-ignored (`.gitignore:4`), untracked since pass 2.
2. **Remote URL (meridian)**: origin still `git@github.com:MasterMidi/nixos.git`
   (repo renamed to `nixos-config`; GitHub redirects so it works). Fix:
   `jj git remote set-url origin git@github.com:MasterMidi/nixos-config.git`
   (jj supports `set-url`; verified via `jj git remote --help`).
3. **Zenith checkout** (`/etc/nixos`, jj-colocated): pre-purge line.
   - Before this run: git `main` = `3bc885e` (pre-purge tip, "ahead 483,
     behind 546" vs rewritten origin/main), HEAD detached at `3bc885e`.
   - **Disclosure**: read-only `jj` commands run over SSH during this
     investigation triggered colocated git exports (jj snapshots/exports on
     every command). Side effect: zenith's git `main` moved `3bc885e` →
     `5832673` (post-purge) and HEAD → `4562c99`. Working copy untouched
     (`jj st` clean before and after). Recorded here for transparency.
   - Zenith `@-` = `4562c99` "unpin detsys nix" = **pre-purge duplicate** of
     post-purge `2487592` (identical author/committer timestamps
     2026-12-01 17:38:17 +0100). Tree diff between the two = exactly the RB-1
     scrub of plaintext literals from historical file versions
     (headscale.nix, aura.nix, mealie.nix, penpot.nix, sonarr.nix,
     cluster-adm.nix, README.md) — i.e. **zenith's working copy and object
     store still contain the pre-scrub plaintext literals on disk**.
   - No evidence of unique unpushed work on zenith: its line is the pre-purge
     history whose content was pushed pre-purge and rewritten on the remote
     (stalwart migration commits verified present in rewritten form:
     `126fae7`, `a2f4140`, `a8f92c8`). JJ oplog: last real activity ~3 weeks
     ago per oplog timestamps (fetch, new, abandon); zenith `main` bookmark
     now at post-purge `5832673`.
   - Meridian's only copy of `4562c99` arrives via the accepted-residual
     stale remote branch `origin/task/configure-local-nix-build-cache`.
   - **Conclusion: zenith needs a re-clone (or local history purge), not just
     a reset** — a hard-reset alone leaves pre-purge plaintext-bearing
     objects in the object store.
4. **Zenith stale kubeconfig**: `/home/michael/.kube/config` dated
   2026-03-04, contains `client-key-data` — the old admin pair rejected
   since pass 5 (client-CA rotation 2026-12-26). Andromeda has no kubeconfig
   (`~` and `/root`). Hyperion and voyager: SSH timed out (offline) —
   check pending.
5. **Aether pangolin pre-repair DB backup**: `find /containers/pangolin
   -name "*pre-secret*"` → **nothing**. The
   `db.sqlite.pre-secret-repair-2027-01-01` backup recorded in run 1 is
   already absent (only `db.sqlite` + `db.sqlite.backup` + `backups/` remain).
   Item verified-done; user to confirm they removed it.
6. **Meridian unpushed work (record only)**: 11 commits on the jj line beyond
   origin/main (`199fd9e`..`007d02e`, incl. all RB-2 bookkeeping); jj
   bookmark `main` at `fcbea97`. Pushing is a separate human gate, out of
   this run's scope unless requested.

### Passes (this run)

| # | Pass | Findings | Owner | Pre-flight | Verification | Rollback | Status |
|---|------|----------|-------|------------|--------------|----------|--------|
| A | RB-3a: relocate terranix workdirs outside repo | NC-05 (relocation part) | agent diff + human file move | user picked `~/.local/state/terranix/` (tilde form, user-edited at gate) | tofu plan from new location, all 3 configs rc=0; dry-build rc=0 | move dirs back + `jj abandon` | EXECUTED + VERIFIED 2027-01-01 (evidence: investigations/rb3a-verification.md); NC-05 closed; commit pending approval |
| B | Remote URL update to nixos-config | cleanup | agent (local git config, gated) | none | `jj git remote list` + fetch OK | set-url back | planned |
| C | Zenith checkout re-clone | cleanup (post-RB-1 residual) | human runbook, agent-prepared | safety bundle first (contains plaintext — delete or sops-encrypt after verify) | fresh clone: post-purge SHAs, `jj st` OK, gitleaks dir scan clean | restore from bundle | planned |
| D | Zenith stale kubeconfig | cleanup (pass-5 residual) | human | user decides: delete vs replace with current sops kubeconfig | old pair rejected / new pair works | restore old file | planned |
| E | Aether pangolin backup | cleanup | record-only | — | verified absent 2027-01-01 | — | verified-done (user confirm) |
| F | Hyperion/voyager kubeconfig check | cleanup | agent (read-only) | hosts online | ls kubeconfig paths | — | blocked (SSH timeout) |

On pass A success: close NC-05 with status_note (relocation done; Storage Box
rotation RB-2d declined by user 2026-12-26 = accepted risk, record in
triage.md). Bookkeeping rides in pass A's change, human-approved at the diff
gate.

- 2027-01-01 - run 2 pass A (RB-3a) EXECUTED + VERIFIED. Workdirs relocated
  to ~/.local/state/terranix/ (tilde form per user edit at the gate); repo
  diff = infra/default.nix workdir x3 + infra/README.md x5 + plans/01 goal.
  On-disk move user-approved and executed; infra/.terranix removed. Verified:
  dry-build .#meridian rc=0; wrappers target the new path (tilde expansion
  tested); tofu plan rc=0 from the new location for all three configs -
  hcloud-storage-box "No changes"; cloudflare-dns 4 adds/2 changes and
  hcloud-aether 1 add, all = user's pre-existing unapplied IPv6 config
  (NET-07 work), not move damage. Pre-existing provider-lock drift in all
  three workdirs (cloudflare 5.27.0 vs 5.30.0, hcloud 1.70.2 vs newer) fixed
  via the README-documented `init -upgrade` relock (user-approved; working
  command is the `.init` wrapper passthru, README's dev-shell instruction is
  stale). NC-05 CLOSED in findings.json (residual: plaintext tfstate on local
  disk, rotation declined = accepted risk). Side observations recorded in
  investigations/rb3a-verification.md: unapplied IPv6 drift pending user
  apply; nested junk dir cloudflare-dns/infra/ (delete recommended, user
  gate); README init instruction stale. Bookkeeping (this log, findings.json,
  evidence file) rides in the pass A change, commit pending human approval.
