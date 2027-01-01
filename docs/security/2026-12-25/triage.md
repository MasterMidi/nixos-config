# Triage record — fleet security audit 2026-12-25

Interactive walkthrough of all 101 findings with the user, held on 2026-12-25.
This document is the authoritative disposition record; `findings.json` in this
directory carries the machine-readable statuses (`open` / `accepted` /
`closed`, with a `status_note` on every closed/accepted finding).

- **Public-repo constraint (user decision):** the repo remote stays public.
  This overrides audit.md's "make the repo private" top action and the
  "make repo private" follow-up in `docs/decisions/2026-12-25-security-audit.md`.
  Exposure is handled by rotation + history purge + explicit acceptance instead.
  Where this record conflicts with audit.md's original phasing, this record wins.
- **No fixes applied.** Fix passes are separate, human-approved diffs (see the
  fix-pass contract in audit.md). NixOS option names must be verified with the
  NixOS MCP server (channel `unstable`) at fix time; recommendations marked
  "verify option name" are deliberately unverified.
- **Session note:** the walkthrough originally ran in a Vibe session that became
  unresumable (a stored `ask_user_question` header exceeded the 20-char schema
  limit, so every resume was rejected). All decisions were recovered from the
  session store and the walkthrough completed in a follow-up session. Nothing
  was lost; this file is the consolidated record.

## Status summary

| Status | Count | Meaning |
|---|---|---|
| open | 82 | approved for fixing — see phasing below |
| accepted | 10 | risk accepted by user; reason in `status_note` |
| closed | 9 | not-a-finding / mitigated / informational / expected |

`findings.json` changes in this change: `status` + `status_note` on the 18
re-dispositioned findings, `schema.status` extended to document `accepted` and
`status_note`, and `summary.by_status` added. NET-06 was already closed by the
audit itself and is untouched. No findings were deleted or renamed.

## Dispositions by walkthrough batch

### Batch 1 — repo exposure
- **NC-06** (critical): closed as not-a-finding — public repo intentional.
- **NC-12** (critical): open, phase 0 — rotate ALL exposed secrets + purge
  history (git filter-repo + force-push), coordinated.
- **NC-05** (critical): open, phase 0/1 — untrack `infra/.terranix/`, rotate
  Storage Box credentials, move tfstate to a local path outside the repo
  (remote backend optional; tfstate contains credentials in plaintext
  wherever it lives).
- **NC-24** (medium): closed as mitigated — artifact policy verified.

### Batch 2 — working-tree secrets
- **NC-01/02/03/10/11**: open, phase 0 — sops migration fix pass FIRST, then
  provider-side rotation by the user. Priority: PocketID/OIDC → WireGuard →
  GitHub PAT + Cloudflare (history) → Storage Box → cluster-admin key
  (history) → rest.
- **NC-04** (medium): accepted — client IDs are public by design.

### Batch 3 — k8s
- **K8-09/10/11/12** (RBAC): open, phase 3. **K8-03/04/05/06 + NC-20** (pod
  security): open, phase 3 pass; document longhorn/media exceptions.
- **K8-01/K8-18**: open — fix is `--disable=traefik` in
  `dendritic-modules/k8s/node.nix`. **K8-02**: open, phase 3 drift cleanup.
- **K8-15/NC-15**: open — Cilium migration in a maintenance window
  (`--flannel-backend=none` + keep `--disable-network-policy`, Cilium via k3s
  helm-controller/auto-deploy; decide kube-proxy replacement + Hubble;
  longhorn pods restart, data safe). Etcd 2379/2380 close NOW; restrict
  10250/6443.
- Side observation: k3s apiserver hiccup at 11:54 on audit day — look later.

### Batch 4 — SSH / host
- **NC-14/HY-01/HY-02/CC-07/CC-18**: open — SSH hardening approved with
  conditions: (a) PRE-FLIGHT verify michael's SSH key is authorized on EVERY
  host (incl. root where deploy-rs needs it) before disabling password auth —
  no lockout; (b) consider an SSH tarpit (endlessh — verify option name via
  NixOS MCP at fix time). Fix = `PasswordAuthentication=false` +
  `PermitRootLogin=prohibit-password` in `dendritic-modules/common.nix` +
  `sshd -T` verification per host incl. aether srvos.
- **HY-04/CC-11/CC-13**: open — fail2ban fleet-wide approved (sshd jail now;
  pangolin/stalwart jails later).
- **HY-03**: open — `system.autoUpgrade` (flake, randomized delay, reboot in
  maintenance window) + rebuild aether NOW to restore rollback generations.
- **CC-02**: open — remove `freenet.service` (meridian); disable + delete unit,
  redeclare properly if ever needed.
- **CC-16/CC-17/HY-05** (drift bundle): open — all three approved: redeploy the
  declared nix-builder key on zenith; identify zenith's hand-dropped root
  `authorized_keys` (show fingerprint first, then declare or remove); fix
  world-writable `/etc/nixos2`.

### Batch 5 — network
- **NET-01** (high): accepted — tailnet trusted by design.
- **NET-02 + HY-12 + CC-15**: open — bind Stalwart admin :4848 and netbird
  management :33073/:8081/:9090 on aether to 127.0.0.1 (or a dedicated mgmt
  interface); fix the netbird bind drift; expose via reverse proxy with auth
  where remote access is needed.
- **NET-04 + HY-10/HY-11**: open — inventory who actually uses 6443 / 10250 /
  NodePorts / llama-server :8080 (zenith), then lock down per inventory.
  **Exception:** the ncps binary cache *:8501 stays read/WRITE for ALL NixOS
  hosts (it is the local binary cache).
- **NET-12 + NC-22/NET-08**: open — extend `inventory/data/hosts.nix`
  (schema + data per repo rules) with the missing tailnet/LAN devices;
  investigate the homeassistant appliance's rpcbind :111 + unidentified
  services; segment or firewall if needed.
- Small items approved: **NET-11** drop the stale `home-assistant.nix` import
  (andromeda); **NET-13** fix meridian's netbird login (client stays);
  **NET-03/HY-13** disable LLMNR fleet-wide (`LLMNR=no` in systemd-resolved);
  **NET-07** align aether's IPv4/IPv6 public posture deliberately;
  **NET-09/10/14** plan a guest-VLAN segmentation project for
  IoT/printers/ISP box.

### Batch 6 — medium
- **CC-01 + HY-16**: accepted with compensating controls — no rootkit scanner
  in nixpkgs; lynis already done; FIM + periodic `nix store verify` tracked
  under the HY-15 ongoing hygiene track; revisit if a maintained scanner
  re-enters nixpkgs.
- **K8-07**: open, phase 3 — `automountServiceAccountToken: false` on workloads
  that don't call the K8s API; dedicated least-privilege SAs where needed.
- **K8-13 + K8-16**: open — clean up now: delete the undeclared
  `kluctl-results` namespace + its 5 `cr-*` result secrets, prune old helm
  release secrets (traefik v1–v8 history in kube-system), re-check
  `longhorn-system/hetzner-storagebox-cifs` CIFS creds after the K8-09 fix.
- **K8-19**: open — enable apiserver audit logging via k3s config
  (`audit-log-path` + rotation; verify option names), ship logs off-node.
- **K8-20**: open — enable k3s secrets encryption at rest
  (`secrets-encryption: true`; verify option name) and rotate cluster secrets
  afterwards (ties into the batch-2 rotation plan).
- **K8-24**: open — covered by the batch-3 decision (restrict 10250/6443) and
  the batch-5 NET-04 inventory-then-lock-down; no separate action.
- **NC-07**: open — folded into the NC-12 history purge (same filter-repo
  pass); add `.jjconflict-side-*` to ignore rules NOW so it cannot recur.
- **NC-13**: accepted — karakeep is no longer used, holds nothing of value;
  the user will remove it at some point.
- **NC-18 + HY-18**: open — `security.sudo.wheelNeedsPassword = true` on
  servers (aether, andromeda); workstations keep NOPASSWD.

### Batch 7 — low
- **CC-03 + CC-04**: open — remove the k3s agent residue
  (`/var/lib/rancher/k3s` agent/data) and `docker rm` the seaweedfs
  container + network on meridian, after a quick reference check.
- **CC-06**: open — identify what loaded `ib_core`, then blacklist.
  **HY-06**: open — `chmod 755 /etc/nix` on zenith + investigate what set
  1777. **HY-07**: open — fix duplicate UID 60582 (gdm-greeter-4/5) on
  meridian/zenith. **HY-08**: open — remove orphaned `/home/deploy` on aether
  (or re-create the user declaratively).
- **HY-09 + NC-16 + CC-05 + NET-05**: open — close all stale firewall openings
  (8081 on meridian/zenith — the OTBR role belongs to voyager per inventory;
  andromeda's HA ports disappear with the approved NET-11 import removal;
  verify no listener first).
- **K8-21**: open — `protectKernelDefaults: true`. **K8-22**: open —
  `chmod 600` PKI `.crt` files. **K8-23**: open — evaluate the remaining CIS
  backlog per workload needs (AlwaysPullImages has registry-availability
  tradeoffs).
- **NC-09**: open — rename `secrets.yaml` / `attic.env` to the
  `*.sops.yaml` / `*.sops.env` convention.
- **NC-19**: accepted — keep the shared fleet nix-builder key; document the
  trust implication; only fix the zenith "Too many authentication failures"
  issue.
- **NC-21**: open — untrack the stray stage dirs + stub `flake.lock`; add
  `.jjconflict-*` and `infra/.terranix/` to ignore rules.

### Batch 8 — info
- **K8-25, K8-26, NC-08, NC-17**: closed as informational / verified-positive.
- **NC-23**: closed as informational; follow-up noted — scan RENDERED
  manifests in CI later, rendered via easykubenix to the local `result/` dir.
- **CC-10 + HY-17**: open — adopt commit-before-build as fleet practice and
  rebuild meridian/andromeda from a clean tree (can ride along with the HY-03
  autoUpgrade work).
- **CC-08**: accepted — Android emulator is intentional dev tooling; binds
  left as-is.
- **CC-09**: open — remove the stale `wg0.nmconnection` WireGuard profile
  (contains keys; no wg interface up).
- **CC-19**: open — verify nothing unique/uncommitted lives in the
  `/var/tmp/nixos` snapshot on zenith, then delete it.
- **CC-12**: closed — expected history: hyperion/hyperion-1 are the user's
  work laptop (WSL), not always online but should retain access; logins used
  the declared fleet key.
- **CC-14**: open — drift check approved: diff live
  `/var/lib/stalwart/config.json` against the `mailserver.nix` module output
  (stalwart was recently migrated v0.16 → v1+ with some manual work; expected
  identical) — close after verification.
- **HY-14 + HY-15**: accepted — ongoing hygiene track (vulnix/lynis in the
  maintenance routine; auditd/FIM/central-logging folded into a later
  hardening pass).
- **K8-08**: open — investigate the Error/Unknown/Pending pods (node drift
  check) as part of the phase-3 k8s pass.
- **K8-14**: open — keep michael's admin kubeconfig working as-is (no fixes
  needed to use it); CREATE a separate read-only kubeconfig for audit/tooling
  use.
- **K8-17**: accepted — dead modules left in place (removal was not selected
  during triage; flagged for confirmation, see below).

## Remediation phasing (consolidated)

### Phase 0 — repo exposure & secrets (start now)
- **NC-12 + NC-07**: coordinated history purge (git filter-repo + force-push)
  including `.jjconflict-side-*` artifacts; rotate ALL exposed secrets; add
  `.jjconflict-*` to ignore rules now.
- **NC-05**: untrack `infra/.terranix/`; move tfstate to a local path outside
  the repo; rotate Storage Box credentials.
- **NC-01/02/03/10/11**: sops migration fix pass first, then provider-side
  rotation (priority order in batch 2 above).
- **NC-21**: untrack stage dirs + stub `flake.lock`; ignore rules for
  `.jjconflict-*` and `infra/.terranix/`.
- **NC-09**: rename to the `*.sops.*` convention.

### Phase 1 — host & drift hygiene
- **CC-02** freenet.service removal; **CC-16** redeploy declared nix-builder
  key (zenith); **CC-17** identify hand-dropped root authorized_keys
  (fingerprint first); **HY-05** fix world-writable `/etc/nixos2`.
- **CC-03/CC-04** meridian leftovers; **CC-06** ib_core blacklist;
  **HY-06** `/etc/nix` mode; **HY-07** duplicate UID; **HY-08** orphaned
  `/home/deploy`.
- **CC-09** wg0 profile removal; **CC-19** `/var/tmp/nixos` snapshot deletion.
- **HY-03** autoUpgrade + aether rebuild now.
- **K8-13/K8-16** kluctl-results + helm release secret cleanup.
- **CC-14** stalwart config drift check (close after verification).
- **CC-10/HY-17** commit-before-build practice + clean rebuilds.

### Phase 2 — network
- **NET-02/HY-12/CC-15** aether admin surfaces → localhost + reverse proxy.
- **NET-04/HY-10/HY-11** inventory then lock down (ncps read/write exception
  for all NixOS hosts).
- **NET-12/NC-22/NET-08** inventory extension + homeassistant investigation.
- **NET-11** stale import removal; **NET-13** netbird login fix;
  **NET-03/HY-13** LLMNR off; **NET-07** IPv4/IPv6 alignment;
  **NET-09/10/14** guest-VLAN project.
- **HY-09/NC-16/CC-05/NET-05** close stale ports; etcd 2379/2380 close now
  (from batch 3).

### Phase 3 — k8s pass (andromeda)
- **K8-09/10/11/12** RBAC; **K8-03/04/05/06 + NC-20** pod security;
  **K8-07** SA token automount.
- **K8-01/K8-18** disable traefik; **K8-02** alloy-syslog drift cleanup.
- **K8-19** audit logging; **K8-20** secrets encryption at rest + rotation.
- **K8-21/22/23** kubelet/CIS hardening; **K8-08** cluster health
  investigation; **K8-14** read-only kubeconfig for tooling; **K8-24**
  restrict 6443/10250 per the NET-04 inventory.

### SSH & host hardening (fleet)
- **NC-14/HY-01/HY-02/CC-07/CC-18** with the pre-flight key-verification
  condition (no lockout) + optional endlessh tarpit.
- **HY-04/CC-11/CC-13** fail2ban fleet-wide.
- **NC-18/HY-18** `wheelNeedsPassword = true` on servers.

### Maintenance window
- **K8-15/NC-15** Cilium migration; **HY-03** reboots.

### Ongoing hygiene
- **HY-14/HY-15** vulnix + lynis in the maintenance routine; auditd/FIM/
  central logging in a later hardening pass.
- **CC-01/HY-16** compensating controls (lynis done; FIM + periodic
  `nix store verify`).
- **NC-23** follow-up: scan rendered manifests in CI (easykubenix output to
  the local `result/` dir).

## Accepted findings (full reasons in `findings.json` `status_note`)

| ID | Severity | Reason (short) |
|---|---|---|
| NC-04 | medium | client IDs public by design |
| NET-01 | high | tailnet trusted by design |
| CC-01 | medium | no rootkit scanner in nixpkgs; compensating controls planned |
| HY-16 | info | same gap as CC-01; compensated |
| NC-13 | medium | karakeep unused, nothing of value; removal later |
| NC-19 | low | shared builder key kept; document trust implication |
| CC-08 | info | Android emulator intentional dev tooling |
| HY-14 | info | ongoing hygiene track (vulnix) |
| HY-15 | info | ongoing hygiene track (lynis) |
| K8-17 | info | dead modules left in place (flagged, see below) |

## Closed findings

| ID | Severity | Reason (short) |
|---|---|---|
| NC-06 | critical | not a finding — public repo intentional |
| NC-24 | medium | mitigated — artifact policy verified |
| NET-06 | info | closed by the audit itself (self-scan limitation validated) |
| K8-25 | info | kube-bench false positives, verified secure |
| K8-26 | info | positive observations, controls verified |
| NC-08 | info | all secret files SOPS-encrypted |
| NC-17 | info | declared binds verified reasonable |
| NC-23 | info | nothing to scan in-repo; CI follow-up noted |
| CC-12 | info | expected history — work laptop WSL should retain access |
| NC-12 | critical | closed 2027-01-01 by security-patch gate — RB-1 residuals formally accepted (see post-triage gate decisions below) |

## Flags & side observations (for review)
- **K8-17** and **CC-08** were recorded as *accepted* because they were not in
  the user's final selections — confirm or correct during review of this diff.
- Side observation from batch 3: k3s apiserver hiccup at 11:54 on audit day —
  look later.
- Zenith nix-builder SSH "Too many authentication failures" (observed during
  the audit) — fix under NC-19/CC-16.
- **NC-13** karakeep: user will remove the service later; accepted meanwhile.

## Post-triage gate decisions (security-patch runs)

Recorded after the original walkthrough; each was a human gate in the
security-patch skill. `findings.json` carries the machine-readable result.

- **2027-01-01 — RB-1 residuals formally accepted → NC-12 closed.**
  Residuals: (1) 18 GitHub PR refs still serve pre-purge commits; (2) remote
  branch `task/configure-local-nix-build-cache` left pointing at full
  pre-purge history. Reason for acceptance: every exposed value is dead or
  rotated — GitHub PATs deleted at GitHub, cluster-admin key rotated via
  pass 5 (old pair verified rejected), Cloudflare Global API Key rotated via
  RB-2n (old key verified HTTP 403), hosts/david values dead with the
  retired host. Residual exposure is historical material only. Revisit
  recommended if any listed value is ever found still live. Addressing
  instead would mean deleting the stale branch and a GitHub support request
  for the PR refs.
- **2027-01-01 — RB-2h redaction incident accepted as risk.** During the
  prowlarr API-key rotation an API error body echoed a 6-char prefix of the
  new key into the session transcript; 26 hex chars remain unknown
  (brute-force infeasible). User declined a final rotation.
- **2027-01-01 — RB-2m marked COMPLETE** (user-confirmed paperless login
  test + old-password rejection).
- **Date correction 2027-01-01:** two RB-2o records previously dated
  2027-01-02 were misdated; committer timestamps confirm 2027-01-01.

`findings.json` `summary.by_status` after these gates: 78 open / 10
accepted / 14 closed (total 102; original audit counts in `audit.md` are
untouched).
