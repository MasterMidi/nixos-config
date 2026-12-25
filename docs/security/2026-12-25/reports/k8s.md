# k8s (k3s) cluster security review — 2026-12-25

Auditor: subagent on meridian. Cluster: k3s on `andromeda` (https://andromeda:6443, kubectl context `default`).
Mode: **read-only** (kubectl get/describe/auth can-i/config view; ssh andromeda read-only + sudo -n where required).
Raw outputs: `reports/raw/k8s/`.

## Executive summary

Single-node k3s cluster (andromeda, v1.36.7+k3s1, NixOS 27.05), 13 namespaces, ~112 pods, 46 services, 39 secrets (names/types only). **26 findings: 1 critical, 7 high, 9 medium, 3 low, 6 info** (K8-01 … K8-26, all status open). Top risks:
1. **K8-09 (critical)**: `longhorn-service-account` can read all secrets cluster-wide and create clusterroles/clusterrolebindings → self-escalation to cluster-admin; it runs the privileged longhorn-manager pod that mounts host `/`.
2. **K8-10 (high)**: stale cluster-admin bindings for `helm-traefik`, `helm-traefik-crd`, `longhorn-support-bundle` SAs.
3. **K8-03/04/05/06/15 (high)**: fleet-wide pod hardening gaps (no runAsNonRoot, allowPrivilegeEscalation, seccomp), privileged longhorn pods with host root mounts, media-stack raw device hostPaths, and no NetworkPolicies outside longhorn-system.
4. **K8-19/20 (medium)**: no API audit logging; secrets unencrypted at rest (kine/SQLite).
Positive: node file permissions, kubelet/apiserver authn/authz defaults, and repo SOPS encryption verified solid (K8-26). All kubectl access was read-only; no secret values were read; remote staging in `andromeda:/tmp/kba` was removed after the audit.

## Findings

(append as found)

## Not run / limitations

(append as encountered)

### K8-01 — high — cluster — Traefik LoadBalancer exposes 80/443 on LAN IP + NodePort range
- Evidence: `kubectl get svc -A -o json` → `kube-system/traefik type=LoadBalancer externalIP=192.168.1.139 ports 80:30366/TCP,443:31691/TCP`; `svclb-traefik` pod binds hostPort 80/443 with NET_ADMIN. Raw: `reports/raw/k8s/svc-all.json`, `pods-all.json`.
- Single-node k3s; serviceLB (klipper-lb) publishes the node's LAN address. Any host on 192.168.1.0/24 (and tailnet, if routed) can reach all traefik-routed apps. No Ingress/Gateway API objects — routing likely via Traefik CRDs (IngressRoute), not audited here.
- Recommendation: confirm traefik entrypoints are intended to be LAN-only; bind to tailnet IP or add middleware IP allowlist; consider `networking.firewall` on andromeda to restrict 30366/31691/80/443 to known hosts (verify option name before applying). Status: open.

### K8-02 — medium — cluster — NodePort UDP/syslog service exposed on all node addresses
- Evidence: `alloy/alloy-syslog-nodeport type=NodePort port 514 nodePort 30514/UDP` (raw: `svc-all.json`). NodePort services are reachable on every node IP (LAN 192.168.1.139 + tailnet 100.109.225.26) at port 30514/UDP; syslog over UDP is unauthenticated and spoofable.
- Recommendation: replace NodePort with ClusterIP + tailnet-only ingress, or restrict via firewall; prefer TCP/TLS syslog. Status: open.

### K8-03 — high — cluster — 107/112 pods have no runAsNonRoot guarantee; 3 pods explicitly runAsUser=0
- Evidence: jq over `pods-all.json` → `root-pods.txt` (107 pods across dawarich/default/immich/kube-system/longhorn-system/media-stack/paperless/spoolman/trek); explicit `runAsUser: 0` on `longhorn-system/longhorn-driver-deployer-*`. Only 5 pods set runAsNonRoot=true (alloy, metrics-server, traefik).
- Recommendation: set pod/securityContext `runAsNonRoot: true` + non-root `runAsUser` per workload in the easykubenix modules under `/etc/nixos/k8s/` (verify option name before applying); exceptions documented for longhorn. Status: open.

### K8-04 — high — cluster — Privilege escalation & writable root fs almost everywhere; no seccomp
- Evidence: jq over `pods-all.json` → 111/119 containers `allowPrivilegeEscalation != false`; only 7/119 `readOnlyRootFilesystem: true`; 110/112 pods have no seccompProfile (2 RuntimeDefault).
- Recommendation: baseline `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true` (with emptyDir for writes), `seccompProfile: RuntimeDefault` cluster-wide via easykubenix defaults (verify option name before applying). Status: open.

### K8-05 — high — cluster — Privileged containers + broad hostPath mounts in longhorn-system (incl. host `/`)
- Evidence: jq over `pods-all.json` → 11 privileged pods (longhorn manager, instance-manager, csi-plugin, share-manager x6, engine-image x2); `instance-manager` mounts hostPath `/`; `longhorn-manager` mounts `/etc`, `/boot`, `/dev`, `/proc`; `longhorn-csi-plugin` mounts `/dev`,`/proc`,`/sys`,`/lib/modules` + SYS_ADMIN. Raw: `pods-all.json`.
- Expected for a CSI storage driver, but compromise of any of these = full node compromise. Many longhorn pods are in Error/Unknown state (see pods-all.txt) — stale privileged pods increase attack surface.
- Recommendation: clean up stale/errored longhorn pods; verify longhorn version & settings; restrict where possible. Status: open.

### K8-06 — high — cluster — media-stack workloads mount raw host devices and host paths
- Evidence: jq over `pods-all.json` → `media-stack/scrutiny` hostPath `/dev/sda`,`/dev/sdb`,`/dev/sdc`,`/run/udev` with capabilities `SYS_ADMIN,SYS_RAWIO`; `qbittorrent`/`bitmagnet` mount `/dev/net/tun` + NET_ADMIN; multiple apps mount `/mnt/hdd`, `/mnt/ssd/appdata/...`; `qbittorrent` mounts hostPath `/var/run/secrets/rendered/WIREGUARD_AIRVPN_CONF` (a rendered WireGuard config on the host). Raw: `pods-all.json`.
- Recommendation: scrutiny raw-disk access is inherent to its function but SYS_ADMIN is excessive — drop to SYS_RAWIO only if possible; ensure `/var/run/secrets/rendered/` on andromeda is root-only (check via ssh); consider longhorn PVCs instead of hostPath for app data. Status: open.

### K8-07 — medium — cluster — ServiceAccount tokens automounted in 102/112 pods; app namespaces use `default` SA
- Evidence: jq over `pods-all.json` → only 10 pods set `automountServiceAccountToken: false`; media-stack/immich/paperless/dawarich/spoolman/trek/default pods all run as SA `default` with token automount.
- Recommendation: set `automountServiceAccountToken: false` on all workloads that don't call the K8s API; create dedicated least-privilege SAs where API access is needed. Status: open.

### K8-08 — info — cluster — Cluster health: numerous pods in Error/Unknown/Completed/Pending
- Evidence: `reports/raw/k8s/pods-all.txt` → ~35 longhorn-system CSI pods Error/Unknown, `immich/immich-ml-nvidia` Pending, `kube-system/nvidia-device-plugin` ContainerCreating, `media-stack/jellyfin` Pending, assorted Completed pods cluster-wide.
- Not directly a security boundary issue, but stale/errored privileged pods (K8-05) and pending GPU workloads deserve attention; may indicate node drift. Status: open.

### K8-09 — critical — cluster — longhorn-service-account can read all secrets cluster-wide AND create clusterroles/clusterrolebindings (self-escalation to cluster-admin)
- Evidence: `kubectl auth can-i --list --as=system:serviceaccount:longhorn-system:longhorn-service-account` (raw: `reports/raw/k8s/can-i-longhorn-sa.txt`) → `secrets [get list watch]`, `clusterrolebindings.rbac.authorization.k8s.io [*]`, `clusterroles.rbac.authorization.k8s.io [*]`; granted by `longhorn-role` (rule: `resources":["secrets","services","endpoints","configmaps","serviceaccounts","pods/log"] verbs get/list/watch` and `resources":["clusterrolebindings","clusterroles"] apiGroups rbac.authorization.k8s.io verbs *`) via binding `longhorn-bind` (raw: `clusterroles.json`, `clusterrolebindings.json`).
- This SA runs the **privileged** `longhorn-manager` pod which mounts hostPath `/`, `/etc`, `/boot`, `/dev`, `/proc` (K8-05). Compromise of that pod = read every secret in the cluster (incl. `longhorn-system/hetzner-storagebox-cifs`, all app secrets) and mint a cluster-admin binding.
- Recommendation: remove `secrets` and `clusterrolebindings/clusterroles` from `longhorn-role` (upstream longhorn role is over-broad for this deployment); scope secret access to specific resourceNames/namespaces; audit via `kubectl auth can-i` after change. Status: open.

### K8-10 — high — cluster — Stale cluster-admin bindings for helm-traefik, helm-traefik-crd, longhorn-support-bundle SAs
- Evidence: `reports/raw/k8s/clusterrolebindings.txt` → `helm-kube-system-traefik` and `helm-kube-system-traefik-crd` (kube-system SAs, age 272d) and `longhorn-support-bundle` (longhorn-system SA) all bound to `ClusterRole/cluster-admin`; verified `kubectl auth can-i '*' '*' --all-namespaces --as=<sa>` = yes for helm-traefik and longhorn-support-bundle. No running pods currently use the helm SAs.
- Recommendation: delete these clusterrolebindings (and the SAs if unused); if helm is needed again, use a scoped role. Any future token issued for these SAs is instant cluster-admin. Status: open.

### K8-11 — medium — cluster — traefik SA can list/read secrets in all namespaces
- Evidence: `kubectl auth can-i list secrets --all-namespaces --as=system:serviceaccount:kube-system:traefik` → yes; role `traefik-kube-system` has `secrets get,list,watch` cluster-wide (raw: `clusterroles.json`).
- Standard for ingress TLS cert lookup, but combined with K8-01 exposure it means any traefik pod compromise reads every TLS/app secret. Recommendation: restrict to namespaces that actually terminate TLS at traefik, or use dedicated cert secrets per namespace with RoleBindings. Status: open.

### K8-12 — medium — cluster — local-path-provisioner-role has wildcard verbs on pods/PVs/endpoints cluster-wide
- Evidence: `reports/raw/k8s/wildcard-roles.txt` → `local-path-provisioner-role verbs=* resources=endpoints,persistentvolumes,pods`; bound to `kube-system/local-path-provisioner-service-account` (`local-path-provisioner-bind`).
- Recommendation: trim to the upstream minimal k3s local-path role (get/list/watch/create on PVs/PVCs, no `*` on pods). Status: open.

### K8-13 — medium — cluster — Secrets inventory observations (names/types only; 39 secrets)
- Evidence: `reports/raw/k8s/secrets-inventory.txt`. No `kubernetes.io/dockerconfigjson` anywhere (good). Notable items:
  - `kluctl-results` ns holds 5 Opaque `cr-*` result secrets — kluctl command results can embed fully rendered manifests (potentially including secret values); namespace age 272d, never cleaned.
  - 15 `helm.sh/release.v1` secrets in kube-system (traefik v1–v8, traefik-crd v1–v7) — old release history retained; helm release secrets contain rendered chart output.
  - `longhorn-system/hetzner-storagebox-cifs` — CIFS backup credentials sitting in a namespace whose SA can read all secrets (K8-09).
- Recommendation: configure kluctl to not store results in-cluster (or purge `kluctl-results`); set helm `historyMax`/purge old releases; treat K8-09 as the priority fix. Status: open.

### K8-14 — info — cluster — Audit identity: meridian kubectl kubeconfig is cluster-admin
- Evidence: `kubectl auth can-i --list` (raw: `can-i-list.txt`) → `*.*` verbs `[*]`; binding `cluster-admin` → group `system:masters` (raw: `clusterrolebindings.txt`). Expected for the k3s admin kubeconfig (`/etc/rancher/k3s/k3s.yaml` on andromeda); noted so loss of this file = full cluster compromise.
- Recommendation: keep k3s.yaml root-only (verified in node-level checks, K8-1x); consider a separate read-only kubeconfig for routine use. Status: open.

### K8-15 — high — cluster — No NetworkPolicies outside longhorn-system (flat east-west network across 10 app namespaces)
- Evidence: `kubectl get networkpolicy -A` (raw: `reports/raw/k8s/networkpolicies.txt`) → only 6 policies, all in `longhorn-system` (longhorn's own). None in media-stack, immich, paperless, dawarich, spoolman, trek, default, alloy, kluctl-results.
- 13 namespaces / ~112 pods share one flat pod network: any compromised pod (e.g. a media-stack app with hostPath mounts, K8-06) can reach every other pod incl. databases (postgres/redis services are ClusterIP but reachable from any pod) and the k3s API via service IPs.
- Recommendation: add default-deny NetworkPolicies per namespace in the easykubenix modules with explicit allow rules (verify option name before applying); at minimum isolate longhorn-system, kube-system and database pods. Status: open.

### K8-16 — medium — cluster — Undeclared namespace `kluctl-results` with 5 result secrets (drift)
- Evidence: running namespaces (`reports/raw/k8s/namespaces.txt`) include `kluctl-results` (age 272d); `grep -rn 'kluctl-results' /etc/nixos --include='*.nix'` → no matches; namespace holds 5 Opaque secrets `cr-*` (raw: `secrets-inventory.txt`). All other running workloads map to modules imported by `/etc/nixos/k8s/cluster.nix` (verified name-by-name, incl. `${app}-` interpolated names in paperless.nix/bitmagnet.nix/immich.nix).
- kluctl result secrets can contain fully rendered manifests (potentially secret values); per scope rule 7, undeclared running state is a compromise signal — here most likely a kluctl tool artifact, but it should be declared, disabled (`--disable-results` / result secrecy settings), or purged.
- Recommendation: purge the namespace or configure kluctl to not persist results in-cluster; add a repo note. Status: open.

### K8-17 — info — repo — Inactive modules `obsidian-livesync.nix`, `subgen.nix` not imported by cluster.nix
- Evidence: `/etc/nixos/k8s/cluster.nix` imports list (raw: repo file) omits `obsidian-livesync.nix` and `subgen.nix`; no matching running workloads (raw: `deployments-all.txt`, `workloads-other.txt`). Runtime and repo are consistent (nothing undeclared running from these), but the modules reference secrets (obsidian couchdb admin/cookie secrets) and would deploy into `default`/`media-stack` if enabled.
- Recommendation: either import+deploy deliberately or delete the dead modules to avoid accidental activation. Status: open.

### K8-18 — info — cluster — k3s auto-deploys traefik via helm-controller on every boot (source of cluster-admin helm SAs)
- Evidence: `reports/raw/k8s/workloads-other.txt` → `kube-system job.batch/helm-install-traefik` and `helm-install-traefik-crd` (Complete, age 11h = last boot); k3s bundles traefik + helm-controller; this creates the `helm-traefik`/`helm-traefik-crd` SAs bound to cluster-admin (K8-10) and 15 helm release secrets (K8-13).
- Recommendation: if traefik is managed via the repo instead, disable k3s bundled traefik (`disable: traefik` in k3s config — verify option name before applying) to eliminate the cluster-admin helm SAs and release-secret accumulation. Status: open.

---

## Node-level / kube-bench results (andromeda)

Method: kube-bench 0.17.0 (nixpkgs pin) staged to `andromeda:/tmp/kba` (binary + cfg; glibc store path already present on host). Benchmark `k3s-cis-1.24` (newest k3s profile in package; cluster runs k3s v1.36.7+k3s1 — **version skew noted**). A single full `master,node` run appeared to hang: root cause = every journal-based audit runs `journalctl -m -u k3s` over a **4 GB journal (~42 s per scan)** × ~50 checks. Workaround: per-group parallel runs; for groups 1.2/1.3/4.2 a patched cfg copy (`/tmp/kba/cfg-fast`) bounded journal reads with `--since=-12h --no-pager` (1 s per scan; boot was 11 h ago so all relevant startup lines are in range). Raw logs: `reports/raw/k8s/kube-bench-group-{1.1,1.2,1.3,1.4,4.1,4.2}.log`; effective component args saved to `kubelet-line.txt` / `apiserver-line.txt`. Totals: 45 PASS / 8 FAIL / 13 WARN / 18 INFO across the six groups; every FAIL/WARN was manually verified against effective config (see below) — several benchmark FAILs are k3s-layout false positives.

### K8-19 — medium — node/cluster — No Kubernetes API audit logging
- Evidence: kube-bench 1.2.19–1.2.22 WARN (`kube-bench-group-1.2.log`); verified absent from effective apiserver args (`raw/k8s/apiserver-line.txt` — no `--audit-log-path*`, no `--request-timeout`). k3s runs with zero extra flags (`/proc/1653/cmdline` = `k3s server` only), so API actions (incl. RBAC changes, secret reads) leave no audit trail.
- Recommendation: enable apiserver audit logging via k3s config (`kube-apiserver-arg: audit-log-path=...` + maxage/maxbackup/maxsize — verify option names before applying), ship logs off-node. Status: open.

### K8-20 — medium — node/cluster — Secrets not encrypted at rest
- Evidence: kube-bench 1.2.30/1.2.31 WARN; no `--encryption-provider-config` in `apiserver-line.txt`; k3s uses kine over SQLite (`--etcd-servers=unix://kine.sock`, DB at `/mnt/ssd/k3s/server/db`, dir 700 root) — all 39 cluster secrets (incl. app credentials, CIFS backup creds) stored unencrypted on disk.
- Recommendation: enable k3s built-in secrets encryption (`secrets-encryption: true` in k3s config — verify option name before applying) and rotate secrets afterwards. Status: open.

### K8-21 — low — node — kubelet `protectKernelDefaults` not set
- Evidence: kube-bench 4.2.6 FAIL (`kube-bench-group-4.2.log`); verified real — key absent from `/mnt/ssd/k3s/agent/etc/kubelet.conf.d/00-k3s-defaults.conf` and CLI args (kubelet default = false), so kubelet may modify kernel tuned sysctls.
- Recommendation: set `protectKernelDefaults: true` via k3s `kubelet-arg` (verify option name before applying). Status: open.

### K8-22 — low — node — PKI certificate files mode 0644
- Evidence: kube-bench 1.1.20 WARN (`kube-bench-group-1.1.log`); manual check: `/var/lib/rancher/k3s/server/tls/*.crt` are `-rw-r--r--` while `*.key` are 600. Mitigation: parent dir `/var/lib/rancher/k3s/server/tls` is `drwx------ root` so non-root users cannot traverse to the certs; certs are public material by design.
- Recommendation: `chmod 600` the .crt files for CIS compliance (defense in depth). Status: open.

### K8-23 — low — cluster — Remaining CIS hardening backlog (verified manual WARNs)
- Evidence: `kube-bench-group-1.2.log` / `1.3` / `4.2`: admission plugins EventRateLimit (1.2.10) and AlwaysPullImages (1.2.12) not enabled; `--request-timeout` unset (1.2.23); `--terminated-pod-gc-threshold` unset (1.3.1); kubelet `eventRecordQPS` unset (4.2.9); kubelet TLS cipher suites not restricted (4.2.13, manual).
- Recommendation: evaluate each against workload needs (AlwaysPullImages has registry-availability tradeoffs); apply via k3s `kube-apiserver-arg`/`kubelet-arg` (verify option names before applying). Status: open.

### K8-24 — medium — node — k3s API :6443 and kubelet :10250 bound to all interfaces
- Evidence: `sudo ss -tlnp` on andromeda → `*:6443` and `*:10250` (users k3s-server), plus `127.0.0.1:10259` only; raw: this report's ssh session (also `nodes.txt` internal IP 192.168.1.139). Host has LAN (192.168.1.139) + tailnet (100.109.225.26) interfaces; apiserver itself binds 127.0.0.1 with k3s supervisor proxying 6443 on `*`.
- kubelet 10250 requires authn/authz (verified webhook mode + client CA, K8-26) but is reachable from any host that can route to the node IPs; effective exposure depends on the host firewall (nft ruleset grep for these ports returned nothing — firewall status to be confirmed by the network-scan area).
- Recommendation: restrict 6443/10250 (and NodePorts 30366/31691/30514, K8-01/02) via `networking.firewall` on andromeda to tailnet/management hosts (verify option name before applying). Status: open.

### K8-25 — info — node — kube-bench false positives documented (verified secure)
- Evidence: benchmark FAILs that manual verification showed are k3s-layout artifacts, not real gaps: 1.2.14 ServiceAccount admission plugin (enabled by default internally; not listed in k3s flag line), 1.2.29 etcd-cafile (k3s uses kine/SQLite, no etcd), 4.2.1 anonymous-auth (config `anonymous.enabled: false`), 4.2.2 authorization-mode (`mode: Webhook`), 4.2.3 client-ca-file (set in `00-k3s-defaults.conf`), 4.2.4 read-only-port (`--read-only-port=0` on CLI; no :10255 listener), 4.2.10 tls-cert-file (set in config). Raw: `kubelet-line.txt`, `apiserver-line.txt`, ssh grep of `/mnt/ssd/k3s/agent/etc/kubelet.conf.d/`.
- Recommendation: when re-running kube-bench on k3s/NixOS, expect these; use the patched-cfg method (bounded journal reads) described above. Status: open.

### K8-26 — info — node — Positive observations (controls verified working)
- Evidence: `/etc/rancher/k3s/k3s.yaml` 600 root:root; `/var/lib/rancher/k3s/server` and `/mnt/ssd/k3s/server` 700 root (node/agent tokens inside, incl. symlinked `/mnt/ssd/k3s/server/token`); all `*.key` files 600; `containerd.sock` 660 root:root; `kine.sock` 600; apiserver `--anonymous-auth=false`, `--authorization-mode=Node,RBAC`, `--profiling=false`, strong TLS cipher suites, `--bind-address=127.0.0.1`; kubelet `anonymous.enabled: false`, `authorization.mode: Webhook`, `readOnlyPort: 0`; no etcd ports listening; repo `k8s/secrets.yaml` is SOPS-encrypted (ENC[AES256_GCM] values only); no `kubernetes.io/dockerconfigjson` secrets in cluster.
- Recommendation: keep these invariants; add them to repo validation. Status: open.

## Not run / limitations

- **not run: trivy k8s vulnerability scan — abandoned for read-only safety.** Attempt 1 failed (`context "cluster" does not exist` — wrong CLI syntax). Attempt 2 (`trivy k8s --report summary`) failed at the default 5 min timeout. Attempt 3 (`--timeout 15m`) was **stopped manually** when its log showed node scanning would use an **in-cluster Job** (node-collector) — creating cluster resources is outside the read-only authorization. Verified afterwards: no trivy/node-collector jobs, pods, deployments or namespaces exist (`kubectl get jobs,pods,deployments,ns -A | grep -i trivy` → no matches), so no writes occurred. Raw: `reports/raw/k8s/trivy-k8s-summary.log`. If desired, rerun with `--disable-node-collector` (workload/image scanning only, read-only) — not done here.
- **not run: single-pass full kube-bench `master,node` run — impractical** (4 GB journal → ~42 s per journal-based audit × ~50 checks); replaced by six parallel per-group runs, three of them with a patched cfg bounding journal reads to `--since=-12h` (method in K8-25). Benchmark profile k3s-cis-1.24 vs running k3s 1.36.7 — version skew.
- **not run: etcd-specific checks** — k3s single server uses kine/SQLite (no etcd); etcd target not applicable.
- **not run: Traefik IngressRoute/middleware CRD review** — no Ingress/Gateway API objects exist; routing is via Traefik CRDs which were out of the read-only command scope used here.
- **not run: host firewall (nftables) rule audit** — cursory grep only; effective port exposure to be confirmed by the network port-scan area.
- Secret values were never read: secrets inventory used names/types only; `k8s/secrets.yaml` read only to confirm SOPS encryption; no `kubectl get secret -o yaml/json` was ever executed.
