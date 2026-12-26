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
| 4 | Sops migration of host literals (incl. approved flag (b): longhorn CIFS_USERNAME) | NC-01, NC-02, NC-03, NC-11 + flag (b) | agent | pass 3 done; values via scripted `sops set`, gate diff redacted | dry-build `.#aether` + `.#andromeda`; pattern re-scan = 0 literals; gitleaks re-scan | `jj abandon`; deployed: `nixos-rebuild switch --rollback` | pending |
| RB-1 | History purge + force-push | NC-12, NC-07/02/05 (history parts) | human | passes 2–4 landed | gitleaks history re-scan clean | pre-purge bundle backup | pending |
| RB-2 | Secret rotation (tiered) | NC-01/02/03/11, NC-12 history-only, NC-05 | human | pass 4 landed (sops refs in place) | provider-side confirm + login tests | n/a | pending |
| RB-3 | tfstate relocation + Storage Box rotation | NC-05 | human | pass 2 landed | `tofu plan` from new location | move back | pending |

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
  `plans/04a-netbird-vpn-mesh.md:289`. The
  `dendritic-modules/k8s/cluster-adm.nix:9` `generate "kubeconfig-andromeda.yaml"`
  is a rendered store-file name, not a source reference — deliberately left.
  Creation-rule note: the three dendritic-modules files match the shared
  unanchored `secrets/.*` rule (any path containing `secrets/`), the same rule
  as before the rename — key coverage unchanged. Extension verified: sops
  decrypt rc=0 ×3, no stale references, dry-build rc=0 for `.#meridian`,
  `.#andromeda`, `.#aether`. Change pending commit approval.

### Pass 4 — sops migration of host literals (+ approved flag (b))
- **Findings:** NC-01 (headscale OIDC client_secret), NC-02 (penpot
  SECRET_KEY + OIDC client secret), NC-03 (aura TMDB API key), NC-11 (aura
  Mediux token, penpot SMTP password + weak DB password, sonarr CF-Access
  pair, mealie weak DB password ×2); flag (b): `k8s/longhorn.nix:42`
  CIFS_USERNAME literal → template key.
- **Files:** `hosts/aether/containers/headscale.nix`,
  `hosts/aether/secrets/secrets.sops.yaml`,
  `hosts/aether/secrets/default.nix`; `hosts/andromeda/containers/`
  `{penpot.nix, jellyfin/aura.nix, sonarr.nix, mealie.nix}`,
  `hosts/andromeda/secrets/secrets.sops.yaml` (post-rename),
  `hosts/andromeda/secrets/default.nix`; `k8s/longhorn.nix` +
  `k8s/secrets.sops.yaml` (flag b).
- **Method:** follow existing in-repo patterns
  (`config.sops.secrets.<NAME>.path`, `config.sops.placeholder.<NAME>`,
  `secrets.env.<NAME>.path`; dotenv format where already used). New keys added
  to the sops files via scripted `sops set` — **no secret values in chat,
  diffs, or reports**; the gate diff is shown with literal values redacted.
  Option names: only patterns already used in-repo; anything new verified via
  NixOS MCP (channel `unstable`) at fix time.
- **Special checks at pass time:** (a) NC-03 aura TMDB key vs existing
  `TMDB_API_KEY` sops value — compare SHA-256 hashes only, reuse the existing
  secret if identical; (b) weak/default DB passwords (mealie, penpot) migrate
  as-is now; rotation (RB-2) replaces them with strong values; (c) flag (b)
  (approved): add a `hetzner_storage_box_543132_sub1_username` (or similar)
  key to `k8s/secrets.sops.yaml` and template the `CIFS_USERNAME` literal.
- **Dry-run:** `jj st && nixos-rebuild dry-build --flake .#aether` and
  `.#andromeda`.
- **Apply:** only after human approval (redacted diff + dry-build output).
- **Verification:** dry-builds succeed; re-run the literal-pattern scan over
  `hosts/` — zero literals for migrated keys; `gitleaks dir --redact`
  re-scan clean for these files.
- **Rollback:** `jj abandon` (working-tree literals restorable; history still
  contains them until RB-1); deployed hosts:
  `nixos-rebuild switch --rollback`.
- **Dependencies:** pass 3; blocks RB-2 (rotation needs sops refs in place).

## Human runbook checklist

Provider-side and coordinated actions the agent cannot perform. The agent
presents each step; the human executes and confirms; done + date recorded
here and in `findings.json` `status_note`.

| # | Step | Findings | Detail (what, where, order) | Verify after | Done (date) |
|---|------|----------|------------------------------|--------------|-------------|
| RB-1 | History purge + force-push | NC-12, NC-07, NC-02/05 history | `git filter-repo` removing: `.jjconflict-*` paths, `infra/.terranix/`, `k8s/media-stack/{cross-seed,linkwarden}.yaml`, `k8s/linkwarden.nix`, old-layout paths (`machines/`, `hosts/servers/nova/`, `hosts/david/`), and historical versions of the literal-bearing host files; then force-push + collaborator notice. Agent re-derives the exact path list at execution time (fresh `gitleaks git` run or decrypt of `raw.tar.gz.sops`) after passes 2–4 land; planning-time mapping in discovery 3. Take a pre-purge bundle backup first. | `gitleaks git` history re-scan = 0 findings | — |
| RB-2a | Rotate OIDC client secrets (PocketID) | NC-01, NC-02 + history: dawarich, trek | Rotate at the PocketID provider: headscale, penpot, dawarich, trek client secrets; update sops values. Priority 1 per triage. | login tests per app | — |
| RB-2b | Rotate app secrets (working-tree literals) | NC-02, NC-03, NC-11 | penpot SECRET_KEY + SMTP + DB password (strong value), aura TMDB + Mediux token, sonarr CF-Access pair, mealie DB password (strong). | app health checks | — |
| RB-2c | Rotate history-only exposures | NC-12 | k8s cluster-admin key (`cluster-adm.nix`), GitHub PAT, Cloudflare API key, linkwarden/cross-seed values (or retire if services are gone), `hosts/david` recyclarr. | re-scan + provider confirm | — |
| RB-2d | Rotate Storage Box credentials | NC-05 | Hetzner Storage Box main + subaccount passwords (tfstate exposure); update tfvars/sops + `k8s/secrets.yaml` longhorn CIFS key. | restic/longhorn backup test | — |
| RB-2e | Not required (evidence-based) | NC-10 | bitmagnet AirVPN WG keys, pocketid encryption key, qui/immich/lldap/paperless/spoolman/obsidian/newt values: templates then and now, absent from repo history — no repo-exposure rotation needed. Re-confirm against a fresh history scan at execution time. | — | — |
| RB-3 | Relocate tfstate outside repo | NC-05 | Move `infra/.terranix/*/terraform.tfstate*` to a local path outside the repo; remote backend optional — tfstate contains plaintext credentials wherever it lives. Update `infra/` docs/scripts accordingly. | `tofu plan` runs from new location | — |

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
  10 accepted / 12 closed. Committed as the pass-3 change
  (docs(security): rename sops files to .sops.* convention); commit id
  recorded in the next progress entry.
