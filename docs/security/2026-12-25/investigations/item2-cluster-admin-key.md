# Item 2 — k8s cluster-admin key (RB-2c): investigation & rotation plan

Date: 2026-12-26. Agent investigation, read-only (meridian + ssh andromeda).
No secret values handled or printed — cert fingerprints (public data), lengths
and counts only. Temporary extracts shredded after use.

## Verdict

**The cluster-admin private key exposed in git history is the LIVE admin
credential of the andromeda k3s cluster.** It still authenticates as
`system:masters` today and is valid until **2027-03-27**. Additionally,
**`origin/main`'s current tip still serves the plaintext `client-key-data`** —
the public repo exposes the live key *right now*, not only historically.

Remediation requires a **client-CA rotation** (k3s has no certificate
revocation — docs.k3s.io/cli/certificate: "Kubernetes does not support use of
Certificate Revocation Lists. If you ever need to revoke a certificate for any
reason (for example, due to a compromised admin kubeconfig), you must perform a
full replacement of the cluster Certificate Authority"). Plan below; pending
human gate.

## Evidence

### Exposure timeline (all verified against refs)

| Commit | Date | Event |
|---|---|---|
| `d9fd492c` | 2026-03-27 | "add cluster adm no secrets" — clean version |
| `f4365dfa` / `bf1f87d7` / `6e9f80e4` | 2026-04-14 | "configure k3s cluster admin credentials" — full kubeconfig (CA + client cert + **client key**, base64) embedded in `dendritic-modules/k8s/cluster-adm.nix` |
| `6e9f80e4` | — | **ancestor of `origin/main`** (verified `merge-base --is-ancestor`) — public since April |
| `653fc13b` | 2026-12-15 | merge; `origin/main` tip version **still contains `client-key-data`** (grep count = 1, verified 2026-12-26) |
| local unpushed line | — | sops-ified clean version (sops placeholders `K3S_ANDROMEDA_CA/CERT/KEY` via `dendritic-modules/secrets/kubeconfig-andromeda.sops.yaml`) — exists only locally; pushing is blocked until RB-1 (audit raw outputs in unpushed commits) |

### Certificate facts (DER SHA-256 fingerprints; public data)

| Cert | Subject | Issuer | Validity | DER sha256 |
|---|---|---|---|---|
| Leaked admin cert (= all 3 April commits) | `system:masters` / `system:admin` | `k3s-client-ca@1774647417` | 2026-03-27 → **2027-03-27** | `dc1e66f4…18aa37` |
| Current sops `K3S_ANDROMEDA_CERT` | same | same | same | `dc1e66f4…18aa37` — **identical to leaked** |
| Server `client-admin.crt` (on andromeda) | same | same | 2026-12-02 → 2027-12-02 | `d974f658…70a8` — regenerated Dec 2, but old cert not revoked |
| Client CA (server) | `k3s-client-ca@1774647417` | self | 2026-03-27 → 2036 | `f35e82f9…6e10` — **unchanged since cluster creation** |
| Server CA (sops `K3S_ANDROMEDA_CA` = server) | `k3s-server-ca@1774647417` | self | 2026-03-27 → 2036 | `69891893…23c6` — identical hist/current/server |

### Liveness proof (decisive)

`kubectl get nodes` from meridian on 2026-12-26 19:47 CET **succeeded**
(`andromeda Ready control-plane 273d v1.36.7+k3s1`) using the sops-rendered
kubeconfig — whose cert+key pair is byte-identical (DER fingerprint) to the
leaked April pair. Therefore the leaked private key authenticates as
cluster-admin **now**. The server-side admin cert was regenerated on
2026-12-02, but because the client CA never changed and k3s/k8s has no CRL,
the old leaked pair remains valid alongside it.

### Cluster facts (read-only, on andromeda)

- Single node (`kubectl get nodes`: only `andromeda`), k3s **v1.36.7+k3s1**.
- Datastore: **sqlite** (`state.db`; `k3s etcd-snapshot ls` → "etcd datastore
  disabled"). Data dir `/var/lib/rancher/k3s` (bind mount of `/mnt/ssd/k3s`,
  per `hosts/andromeda/configuration.nix` `--data-dir=/mnt/ssd/k3s`).
- k3s is **NixOS-module-managed** (`services.k3s`, systemd unit from nix
  store); no `/etc/rancher/k3s/config.yaml`; no fixed node token in repo
  config (auto-generated, server-CA-hash-pinned — unaffected as long as the
  server CA is not rotated).
- `k3s certificate rotate` and `k3s certificate rotate-ca` both available.
- Baseline PEM sha256 of all `server/tls/client-*.crt` and
  `agent/client-*.crt` captured 2026-12-26 19:48 (in session log; re-capture
  at execution time).

### Related item-3 result (same session)

The current terranix `cloudflare_api_token` (53 chars, in
`infra/secrets/secrets.sops.yaml`) was scanned against **all 5275 commits
across all refs** (fixed-string `git grep`, value transited a pipe only, never
written to disk): **zero matches — never leaked**. User keeps the token; the
deleted nova-era Cloudflare keys were different values. Note: the on-disk
`infra/.terranix/cloudflare-dns/terraform.tfstate` contains that token in
plaintext (same disk-only exposure class as the Storage Box tfstates → RB-3).

## Rotation plan (Pass 5 — cluster change, human gate required)

**Scope decision: rotate ONLY the client CA.** The leaked private material was
the client-admin key only. The server CA, request-header CA, etcd CAs and
`service.key` never appeared in the repo. Keeping them means: node token
(server-CA-hash-pinned) stays valid, service-account tokens stay valid, pods
keep trusting the apiserver (server CA unchanged) — blast radius contained to
client-cert authentication on a single node.

1. **Timing:** maintenance window (`inventory.maintenance.windows.nightly`
   22:00–06:00) or immediate with the human supervising. Expected impact:
   brief API outage during `systemctl restart k3s` (minutes); possible
   kubelet/longhorn pod restarts; single node = all workloads on one host.
2. **Backup (consistent):** `systemctl stop k3s` → `cp -a
   /var/lib/rancher/k3s /mnt/ssd/k3s-backup-pre-ca-rotate-2026-12-26` (sqlite
   needs a stopped server for a consistent copy) → `systemctl start k3s` →
   verify `k3s kubectl get nodes` Ready.
3. **Generate new client CA** (fresh self-signed, ~10y, RSA 2048, CN
   `k3s-client-ca@<unix-ts>`; via `nix shell nixpkgs#openssl` on andromeda).
   Deliberately NOT cross-signed by the old CA — cross-signing would keep the
   leaked cert chaining to a trusted root and defeat the eviction.
4. **Stage:** `/root/k3s-ca-rotate/tls/{client-ca.crt,client-ca.key}` (0600).
   Partial staging is supported (docs: rotate-ca can install only selected
   files, e.g. the service.key example).
5. **Load:** `k3s certificate rotate-ca --path=/root/k3s-ca-rotate` — try
   without `--force` first; if integrity checks reject the non-cross-signed
   CA, re-run with `--force` (documented for self-signed CA replacement; ADR
   `docs/adrs/ca-cert-rotation.md` confirms disruptive replacement is the
   supported path for autogenerated CAs). No agents exist to reconfigure; the
   node token is server-CA-pinned and unchanged.
6. **Restart:** `systemctl restart k3s`; watch `journalctl -u k3s -f`;
   `k3s kubectl get nodes` until Ready. If the node stays NotReady or component
   leaves were not regenerated (compare fingerprints vs baseline), run
   `k3s certificate rotate --service admin --service controller-manager
   --service scheduler --service kubelet --service kube-proxy --service
   auth-proxy --service supervisor --service cloud-controller --service
   k3s-controller` and restart again.
7. **Verify eviction (decisive):** from meridian, `kubectl get nodes` with the
   CURRENT kubeconfig (the leaked pair) must **fail** (TLS/401). Then update
   the sops file (step 8) and re-test — must succeed with the new pair.
8. **Update sops:** extract the new admin pair from
   `/etc/rancher/k3s/k3s.yaml` on andromeda (verify `certificate-authority-data`
   still fingerprints `69891893…` = server CA unchanged); write into
   `dendritic-modules/secrets/kubeconfig-andromeda.sops.yaml` via a sops
   editor-script (values never transit chat or command lines; temp files 0600,
   shredded after). Commit as its own gated change.
9. **Roll out + verify:** home-manager switch on meridian (kubeconfig template
   re-renders from sops); `kubectl get nodes` works with the new pair; cluster
   health: nodes Ready, `kubectl -n longhorn-system get volumes` healthy, pods
   running. Other machines pick up the new kubeconfig on their next switch
   (their old one is dead after step 5 — expected).
10. **Record:** `findings.json` NC-12 note + `fix-plan.md` pass status +
    evidence in this file; shred staging dir and backups containing old key
    material on a schedule (the backup retains the old CA — store securely,
    delete after verification).

**Rollback:** stop k3s, restore `/var/lib/rancher/k3s` from the step-2 backup,
start k3s (old CA and leaves return; the leaked key is valid again — accepted
residual until a retry). Repo-side: `jj abandon` the sops change.

**Status:** drafted 2026-12-26, pending human gate (timing + execution driver).

## Execution record (2026-12-26, agent-driven, gate: "now, I drive")

1. **Pre-flight backup:** k3s stopped; targeted copy (server/db, server/tls,
   token/node-token/agent-token/cred/etc/manifests/static, agent certs/keys/
   kubeconfigs/etc) to `/mnt/ssd/k3s-backup-pre-ca-rotate-2026-12-26` (48M,
   102 files, chmod 700); k3s started, node Ready ~5s. The full 149G data dir
   was NOT copied — `agent/containerd` images are untouched by CA rotation.
2. **New client CA** generated on andromeda (openssl 3.6.0 from nix store):
   self-signed RSA-2048, CN=`k3s-client-ca@1798311322`, valid 2026-12-26 →
   2036-12-23, `basicConstraints critical CA:TRUE`, `keyUsage certSign+cRLSign`.
   Deliberately NOT cross-signed (clean break). Staged at
   `/root/k3s-ca-rotate/tls/` (700).
3. **rotate-ca:** without `--force` REJECTED (error 30392: "new CA bundle
   contains only a single certificate but should include root or intermediate
   CA certificates") — cancelled without changes (client-ca.crt verified
   unchanged). With `--force` (documented path for non-cross-signed
   self-signed CA replacement): "certificates saved to datastore", rc=0.
   Only client-ca was staged; server-ca / request-header-ca / etcd CAs /
   service.key untouched.
4. **Restart:** node Ready ~5s. New client CA on disk (PEM sha `e54f18f1…` ==
   staged). k3s auto-regenerated ALL client-CA-signed leaf certs on startup
   (admin `136b69bc…`, controller, scheduler, kubelet, kube-proxy, supervisor,
   cloud-controller, k3s-controller — fingerprints changed vs baseline).
   `client-auth-proxy` unchanged — issuer verified as
   `k3s-request-header-ca@1774647417` (not rotated, correctly unaffected).
5. **EVICTION VERIFIED:** meridian kubectl with the old (leaked) pair →
   "error: You must be logged in to the server (Unauthorized)". The leaked
   cluster-admin key is dead.
6. **sops update:** new admin pair extracted from `/etc/rancher/k3s/k3s.yaml`
   (CA verified unchanged = server CA fp `69891893…`; cert verified == server
   `client-admin.crt` PEM sha `136b69bc…`); `K3S_ANDROMEDA_CERT/KEY` replaced
   in `dendritic-modules/secrets/kubeconfig-andromeda.sops.yaml` via the sops
   editor mechanism (recipients preserved; values never transited chat or
   command lines; temp files 600 + shredded). End-to-end test: temp
   kubeconfig built from the updated sops values → `kubectl get nodes` from
   meridian → andromeda Ready.
7. **Health:** 112 pods, 87 Running/Completed; longhorn volumes all
   attached/healthy; events clean (normal startup manifests; one pre-existing
   cosmetic coredns DNSConfigForming warning). 25 pods in Error/Unknown at
   0/1 have ages 51d / 43–45h / 2d14h — PRE-EXISTING drift (matches open
   finding K8-08 cluster health investigation), not caused by this rotation.
8. **Post-rotation backup:** current tls + tokens + agent certs copied to
   `/mnt/ssd/k3s-backup-post-ca-rotate-2026-12-26` (292K, chmod 700); new
   client-ca.key on disk verified == staged (sha `ed0d8b46…`). Staging dir
   `/root/k3s-ca-rotate` retained (root-only) as new-CA key backup.
9. **Residuals:** meridian cutover DONE 2026-12-26 (nixos-rebuild switch;
   stale ~/.kube/config holding the old pair removed + shredded with user
   approval — OTHER MACHINES may need the same cleanup at their next
   switch); pre-rotation backup contains old CA material + the live
   service.key — keep root-only, shred after the purge dust settles;
   dawarich/trek deploy + rollout restart DONE (secrets hash-verified,
   pods Running) — browser login tests pending user; bookkeeping in
   fix-plan.md / findings.json.
