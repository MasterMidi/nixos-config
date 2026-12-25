# Hygiene baseline — fleet security audit 2026-12-25

- **Area:** hygiene (security hygiene baseline per host)
- **Auditor:** hygiene subagent on `meridian`
- **Window:** 2026-12-25 10:58Z – 11:25Z (UTC) — **Status: COMPLETE** (all four hosts: lynis + vulnix + hygiene checks done; all background processes stopped; all remote `/tmp` artifacts removed)
- **Targets:** meridian (local), aether, andromeda, zenith (ssh, `BatchMode=yes`)
- **Method notes:**
  - Lynis 3.1.7 run per host via resolved store path (`nix build nixpkgs#lynis --no-link --print-out-paths`) under `sudo -n`, logs written to `/tmp/lynis-<host>.log` + `-report.dat`, copied back to `reports/raw/hygiene/<host>/` and deleted on the host. Run as background processes.
  - Vulnix 1.12.5 per host (`vulnix --system /run/current-system --json`). The default NVD mirror failed on meridian (`requests.exceptions.ConnectionError: HTTPSConnectionPool(host='nvd.nist.gov', port=443): Read timed out` — vulnix uses a hard 10 s read timeout and the 2026 feed is 58 MB). Workaround: feeds pre-downloaded with curl to `/tmp/nvd-mirror` (2021–2026 + modified, ~170 MB), served on `127.0.0.1:8877`, vulnix run with `-m http://127.0.0.1:8877/ -c /tmp/vulnix-cache`; the warm cache (last_update < 2 h ⇒ vulnix skips downloads entirely, see `nvd.py relevant_archives()`) was then copied to each remote's `/tmp/vulnix-cache` and deleted afterwards. aether could not run vulnix on-host at all (system `.drv` missing — see Not run), so its scan was produced by driving vulnix 1.12.5's own matching engine (driver preserved at `raw/hygiene/_tools/vulnix-driver.py`, validated on meridian against the real `vulnix --system` output) centrally against aether's `nix-store -qR /run/current-system` path list with the same warm cache — runtime closure only.
  - All remote writes confined to `/tmp` and cleaned up (verified). No repo files outside `docs/security/2026-12-25/` touched. Nothing committed.

## Findings index

| ID | Severity | Scope | Title | Status |
|----|----------|-------|-------|--------|
| HY-01 | high | meridian, andromeda, zenith | SSH password authentication enabled (nixpkgs default), usable user password, no brute-force protection | open |
| HY-02 | high | andromeda | `PermitRootLogin yes` declared and effective | open |
| HY-03 | medium | fleet | No automatic security updates; aether 19 days stale with only 1 generation left (no rollback) | open |
| HY-04 | medium | fleet | No fail2ban/sshguard declared or running on any host | open |
| HY-05 | medium | meridian | World-writable legacy config checkout `/etc/nixos2` (1686 files, 302 dirs, incl. `.git` and `secrets/`) | open |
| HY-06 | low | zenith | `/etc/nix` directory mode 1777 (world-writable, sticky) | open |
| HY-07 | low | meridian, zenith | Duplicate UID 60582 (gdm-greeter-4 / gdm-greeter-5); lynis AUTH-9208 | open |
| HY-08 | low | aether | Orphaned `/home/deploy` (uid 991) with no matching passwd entry | open |
| HY-09 | low | meridian, zenith, andromeda | Declared firewall ports with no listener (stale openings: 8081, 8123, 30089, 2379, 2380) | open |
| HY-10 | low | andromeda | ncps cache on `*:8501` with `allowPutVerb=true`, reachable from whole tailnet/cluster via trusted interfaces; declared port 30089 mismatch | open |
| HY-11 | low | zenith | llama-server on tailnet IP `:8080` open to all tailnet peers, no auth | open |
| HY-12 | info | aether | netbird-server listens on `*:33073/:8081/:9090` with no explicit firewall rules (blocked externally, open via trusted tailscale0) | open |
| HY-13 | info | meridian, andromeda, zenith | LLMNR (systemd-resolve `:5355`) enabled; currently firewalled but a poisoning vector if rules change | open |
| HY-14 | info | fleet | Vulnix CVE exposure per host (counts + top-10 in host sections); name-match false-positive caveat; aether scan needed workaround | open |
| HY-15 | info | fleet | Lynis hardening indices 60–63 with recurring suggestions (auditd, FIM, central logging, malware scanner) | open |
| HY-16 | info | repo/fleet | chkrootkit/rkhunter unavailable in nixpkgs (removed upstream) — rootkit-scan gap | open |
| HY-17 | info | meridian, andromeda | Running systems built from "dirty" worktree (`27.05.20261216.dirty`) — provenance unclear | open |
| HY-18 | info | fleet | `%wheel` sudo is NOPASSWD on all hosts (declared `security.sudo.wheelNeedsPassword = false`) | open |

---

## Findings detail

### HY-01 — SSH password authentication enabled on meridian/andromeda/zenith (high)
- **Scope:** meridian, andromeda, zenith (aether is *not* affected — see evidence)
- **Evidence:** `sudo sshd -T` per host → `reports/raw/hygiene/<host>/sshd-T-filtered.txt`:
  - meridian: `PasswordAuthentication yes`, `KbdInteractiveAuthentication yes`, `PermitRootLogin prohibit-password`
  - andromeda: `PasswordAuthentication yes`, `KbdInteractiveAuthentication yes`, `PermitRootLogin yes`
  - zenith: `PasswordAuthentication yes`, `KbdInteractiveAuthentication yes`, `PermitRootLogin prohibit-password`
  - aether: `PasswordAuthentication no`, `KbdInteractiveAuthentication no` (hardened via `inputs.srvos.nixosModules.server`, imported in `hosts/aether/default.nix`; **not** declared in the fleet repo)
  - `passwd -S` (`reports/raw/hygiene/<host>/passwd-status.txt`): `michael P …` (usable password) on all four hosts; root `L` (locked) everywhere.
  - Repo grep: no `passwordAuthentication`/`PasswordAuthentication` declaration anywhere in `hosts/`, `dendritic-modules/`, `inventory/`; `nix eval .#nixosConfigurations.<h>.config.services.openssh.settings.PasswordAuthentication` → aether `false`, meridian/andromeda/zenith `true` (nixpkgs pin default is `default = true`, verified in pinned `sshd.nix` line ~551 on both pins 20261129 and 20261216).
  - Port 22 is open on all interfaces on all hosts (`services.openssh.openFirewall = true` in `dendritic-modules/common.nix:10-13`; nft `tcp dport 22 jump nixos-fw-accept` in every `nft.ruleset`).
- **Recommendation:** declare `services.openssh.settings.PasswordAuthentication = false;` and `services.openssh.settings.KbdInteractiveAuthentication = false;` in `dendritic-modules/common.nix` so all hosts match aether (verify option name before applying). Keep key-only auth; the fleet already manages keys declaratively (`users.mutableUsers = false`).

### HY-02 — PermitRootLogin "yes" on andromeda (high)
- **Scope:** andromeda
- **Evidence:** declared `hosts/andromeda/configuration.nix:77-80` (`services.openssh = { enable = true; settings.PermitRootLogin = "yes"; };`); effective `sshd -T` → `PermitRootLogin yes` (`reports/raw/hygiene/andromeda/sshd-T-filtered.txt`). Root password is locked (`root L` in `passwd-status.txt`), so this currently permits root **pubkey** login only — but combined with HY-01 it removes a defense layer on a server that also runs k3s.
- **Recommendation:** change to `settings.PermitRootLogin = "prohibit-password";` or `"no"` in `hosts/andromeda/configuration.nix` (verify option name before applying); use `sudo` from the `michael` wheel account instead.

### HY-03 — No automatic security updates; aether stale with no rollback generation (medium)
- **Scope:** fleet (worst: aether)
- **Evidence:** `grep -rn autoUpgrade hosts/ dendritic-modules/ inventory/` → no matches; `systemctl list-timers --all | grep -iE 'upgrade|fail2ban|sshguard'` → empty on all four hosts (`reports/raw/hygiene/<host>/timers-filtered.txt`, 0 bytes). Patch levels (`reports/raw/hygiene/<host>/patchlevel.txt`):
  - aether: `27.05.20261129.e713fda`, current-system built **2026-12-06** (19 days old at audit time), **only 1 generation exists** (`system-157-link`; older generations garbage-collected — no rollback possible)
  - zenith: `27.05.20261206.f13cc22`, built 2026-12-14 (11 days), 3 generations (1709–1711)
  - meridian: `27.05.20261216.dirty`, built 2026-12-24, 15 generations (130–144)
  - andromeda: `27.05.20261216.dirty`, built 2026-12-25 00:50, 3 generations (576–578)
- **Recommendation:** enable `system.autoUpgrade` (or a scheduled `nixos-rebuild` via timer) at least on aether — it is internet-facing (verify option name before applying). Rebuild aether from the current pin and keep ≥2 generations (`nix.gc` settings) so rollback stays possible.

### HY-04 — No brute-force protection on any host (medium)
- **Scope:** fleet
- **Evidence:** `systemctl status fail2ban` / `sshguard` → "Unit … could not be found" on all four hosts (`reports/raw/hygiene/<host>/bruteforce-status.txt`); no `services.fail2ban`/`services.sshguard` anywhere in the repo; no related timers. Combined with HY-01 (password auth on 3 hosts, port 22 open on all interfaces incl. aether's public IP — although aether itself has password auth off).
- **Recommendation:** enable `services.fail2ban` (with an sshd jail) or `services.sshguard` on internet/LAN-exposed hosts, at minimum aether and andromeda (verify option names before applying).

### HY-05 — World-writable `/etc/nixos2` on meridian (medium)
- **Scope:** meridian
- **Evidence:** `ls -ld /etc/nixos2` → `drwxrwxrwx 14 michael users … /etc/nixos2` (mode 777); `sudo find /etc -xdev -perm -0002` → 1686 world-writable files / 302 world-writable dirs, virtually all under `/etc/nixos2` incl. `.git/`, `.direnv/bin/`, `pkgs/`, `scripts/`, `secrets/` (`reports/raw/hygiene/meridian/etc-worldwritable-files.txt`, `etc-worldwritable-dirs.txt`). It is an old checkout of `git@github.com:MasterMidi/nixos.git` (last commits 2025), a stale duplicate of the fleet config living inside `/etc`. Any local user can modify it; anything that ever builds from it as root is a privilege-escalation path.
- **Recommendation:** delete `/etc/nixos2` or `chmod -R o-w` it; verify no systemd unit/flake references it; confirm `secrets/` inside is SOPS-encrypted before removing.

### HY-06 — `/etc/nix` mode 1777 on zenith (low)
- **Scope:** zenith
- **Evidence:** `sudo find /etc -xdev -perm -0002 -type d` → `/etc/nix` (`reports/raw/hygiene/zenith/etc-worldwritable-dirs.txt`); `ls -ld /etc/nix` → `drwxrwxrwt root root` containing `nix.conf` (root:root 644), `nix.custom.conf` and `registry.json` (symlinks to `/etc/static/nix/`), `sentry-endpoint`. Sticky bit + root-owned files limit direct tampering, but the directory should not be world-writable.
- **Recommendation:** `chmod 755 /etc/nix` on zenith; investigate what set 1777 (verify expected mode before applying).

### HY-07 — Duplicate UID 60582 on meridian and zenith (low)
- **Scope:** meridian, zenith
- **Evidence:** `/etc/passwd` (`reports/raw/hygiene/<host>/passwd.txt`): `gdm-greeter-5:x:60582:…` and `gdm-greeter-4:x:60582:…` on both hosts; lynis warning `AUTH-9208|Multiple accounts found with same UID` on meridian (`reports/raw/hygiene/meridian/lynis-report.dat`). No uid-0 duplicates found on any host.
- **Recommendation:** investigate the GDM greeter user generation (likely repeated `users.users.gdm-greeter-*` definitions); ensure unique UIDs (verify option names before applying).

### HY-08 — Orphaned `/home/deploy` on aether (low)
- **Scope:** aether
- **Evidence:** `ls -ld /home/*` → `drwx------ 2 991 987 … /home/deploy` (`reports/raw/hygiene/aether/perm-ls.txt`) but no uid 991 in `/etc/passwd` (`reports/raw/hygiene/aether/passwd.txt`); no `deploy` user declared in `hosts/aether/`.
- **Recommendation:** remove the orphaned home or re-create the user declaratively if still needed; check whether a removed `deploy` user left data behind.

### HY-09 — Declared firewall ports with no listener (low)
- **Scope:** meridian, zenith, andromeda
- **Evidence:** compare `nft.ruleset` accept rules vs `ss-tlnp-root.txt` per host:
  - meridian: `tcp dport 8081 accept` declared (`hosts/meridian/configuration.nix:54`) — no listener on 8081
  - zenith: `tcp dport 8081 accept` declared (`hosts/zenith/configuration.nix:51`) — no listener on 8081 (the actual llama service uses 8080 on tailscale0, declared in `hosts/zenith/services/default.nix`)
  - andromeda: `tcp dport 8081/8123 accept` (`hosts/andromeda/home-assistant.nix:9-12`, HA/OTBR not running on the host), `tcp dport 30089 accept` (`hosts/andromeda/configuration.nix:90` — nothing in the repo references 30089; ncps actually listens on 8501), `tcp dport 2379/2380 accept` (`dendritic-modules/k8s/node.nix:15-20` — single-node k3s, no etcd listeners)
- **Recommendation:** prune stale `networking.firewall.allowedTCPPorts` entries or document why they are kept open; each open-but-unused port is unnecessary attack surface (verify option names before applying).

### HY-10 — ncps cache exposed via trusted interfaces with write verb enabled (low)
- **Scope:** andromeda
- **Evidence:** `ss-tlnp-root.txt`: `*:8501 users:((".ncps-wrapped",pid=1740))` — listening on all interfaces; nft has **no** global accept rule for 8501, but `iifname tailscale0/cni0/flannel.1/podman* jump nixos-fw-accept` makes it reachable from the whole tailnet and the k3s cluster. `hosts/andromeda/ncps.nix` sets `cache.allowPutVerb = true` (comment: `nix copy --to http://andromeda:8501/upload`) while the declared firewall port is 30089 (HY-09).
- **Recommendation:** bind ncps to the tailnet interface or add an explicit `networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 8501 ]` rule and remove the stale 30089; review whether `allowPutVerb` must be open to the entire tailnet (verify option names before applying).

### HY-11 — llama-server open to all tailnet peers without auth (low)
- **Scope:** zenith
- **Evidence:** `ss-tlnp-root.txt`: `100.109.203.141:8080 users:(("llama-server",pid=676622))` bound to the tailnet IP; nft: `iifname "tailscale0" tcp dport 8080 jump nixos-fw-accept`. Declared in `hosts/zenith/services/default.nix` (`services.llama-cpp-router` with `host = tailscaleIPv4`, `port = 8080`, `openFirewall = true`, `openFirewallInterface = "tailscale0"`) — so this is intended, but any tailnet peer can consume GPU inference and reach the model endpoint with no authentication.
- **Recommendation:** restrict with source-specific firewall rules or put an authenticating reverse proxy in front; confirm tailnet ACLs limit who can reach zenith:8080.

### HY-12 — netbird-server listeners without explicit firewall rules on aether (info)
- **Scope:** aether
- **Evidence:** `ss-tlnp-root.txt`: `*:33073`, `*:8081`, `*:9090` all `netbird-server`; `nft.ruleset` has no accept rules for 33073/8081/9090 (blocked from public/LAN by `nixos-fw-log-refuse`; reachable via trusted `tailscale0` and `lo`). Declared firewall in `dendritic-modules/services/netbird.nix:118-121` only opens `allowedUDPPorts=[3478]` and `interfaces.podman1.allowedTCPPorts=[8080]`. Public exposure on aether otherwise matches declarations: tcp 22/25/465/587/993 (mailserver.nix:211-216), podman DNAT 443→10.89.0.8:443 and UDP 21820 (pangolin container, `hosts/aether/containers/pangolin/default.nix:305`).
- **Recommendation:** bind netbird-server to specific interfaces or add explicit rules; verify 9090 (metrics?) is not meant to be reachable from the tailnet.

### HY-13 — LLMNR enabled on three hosts (info)
- **Scope:** meridian, andromeda, zenith (aether: no 5355 listener)
- **Evidence:** `ss-tlnp-root.txt` / `ss-ulnp-root.txt`: `systemd-resolve` listening on `0.0.0.0:5355` and `[::]:5355` (TCP+UDP). No nft accept rule for 5355 on any host, so it is currently firewalled — but LLMNR is a classic LAN poisoning vector and becomes exposed if firewall rules are relaxed. mDNS udp/5353 *is* opened globally on meridian/andromeda/zenith (declared via `dendritic-modules/mdns.nix`).
- **Recommendation:** set `services.resolved.llmnr = "false"` (verify option name before applying) on hosts that do not need LLMNR.

### HY-14 — Vulnix CVE exposure per host (info)
- **Scope:** fleet
- **Evidence:** `reports/raw/hygiene/<host>/vulnix.json` (command: `nix shell nixpkgs#vulnix -c vulnix --system /run/current-system --json -c /tmp/vulnix-cache [-m http://127.0.0.1:8877/]`; aether via `-R --from-file` workaround, see not-run notes). Counts (distinct CVEs by max CVSSv3 base score; pkg-CVE pairs in parentheses):
  - meridian: 139 packages, **665 CVEs** (1009 pairs): 44 critical / 230 high / 316 medium / 75 low
  - andromeda: 101 packages, **325 CVEs** (425 pairs): 22 critical / 112 high / 165 medium / 26 low
  - zenith: 141 packages, **684 CVEs** (1047 pairs): 52 critical / 236 high / 320 medium / 76 low
  - aether: 26 packages, **63 CVEs**: 7 critical / 25 high / 28 medium / 3 low — **runtime-closure only** via the driver workaround (on-host `vulnix --system` impossible: system .drv absent); not comparable to the other three (see aether host section)
- **Caveat:** vulnix matches NVD by product name+version; several top hits are name collisions (e.g. Haskell `network-3.2.9.0`, `curl-0.4.49` bindings, `ShellCheck-0.11.0`) and are false positives. Treat counts as indicative; top-10 lists per host are in the host sections below.
- **Recommendation:** triage the critical/high lists per host (real candidates: `glibc-2.42` CVE-2026-5450, `brotli-1.2.1` CVE-2026-111497, `cargo` CVE-2026-58521/14363, `firefox/thunderbird-161` CVE-2026-147xxx on zenith); update the nixpkgs pin fleet-wide and rebuild; maintain a vulnix whitelist for verified false positives.

### HY-15 — Lynis hardening indices 60–63, recurring suggestions (info)
- **Scope:** fleet
- **Evidence:** `reports/raw/hygiene/<host>/lynis-report.dat` + `lynis.log`:
  - meridian: hardening index **63**, 1 warning (AUTH-9208, see HY-07), 28 suggestions
  - andromeda: hardening index **62**, 0 warnings, 28 suggestions
  - zenith: hardening index **62**, 1 warning (AUTH-9208, see HY-07), 26 suggestions
  - aether: hardening index **60**, 0 warnings, 29 suggestions (incl. BOOT-5122 GRUB password, HTTP-6710/6714 nginx)
  - Recurring suggestions: enable `auditd` (ACCT-9628), file-integrity tool (FINT-4350), external log host (LOGG-2154), malware scanner (HRDN-7230), password aging/hashing rounds (AUTH-9230/9286), PAM password-strength module (AUTH-9262), separate /home /tmp /var partitions (FILE-6310), disable unused protocols dccp/sctp/rds/tipc (NETW-3200), systemd service hardening (BOOT-5264), sysctl tuning (KRNL-6000). Note: lynis FIRE-4590 ("configure a firewall") is a false positive — nftables rulesets are present on all hosts but lynis does not detect nft.
- **Recommendation:** prioritize auditd + central logging on aether (internet-facing), then FIM; review per-host suggestion lists in the raw report files.

### HY-16 — No rootkit scanner available (info)
- **Scope:** repo/fleet
- **Evidence:** scope.md known gap: `chkrootkit` and `rkhunter` are removed from nixpkgs (unmaintained upstream); not attempted per scope rules.
- **Recommendation:** compensate with lynis (done), file-integrity monitoring (HY-15) and periodic `nix store verify`/`nix-store --verify` checks; revisit if a maintained rootkit scanner re-enters nixpkgs.

### HY-17 — Systems built from dirty worktree (info)
- **Scope:** meridian, andromeda
- **Evidence:** `nixos-version` → `27.05.20261216.dirty` on both (`reports/raw/hygiene/<host>/patchlevel.txt`); the `.dirty` suffix means the flake was evaluated with uncommitted changes at build time.
- **Recommendation:** commit (jj describe/new) before building fleet systems so running configurations are traceable to repo revisions; rebuild meridian/andromeda from a clean tree.

### HY-18 — NOPASSWD sudo for %wheel on all hosts (info)
- **Scope:** fleet
- **Evidence:** `/etc/sudoers` on all four hosts: `%wheel ALL=(ALL:ALL) NOPASSWD:SETENV: ALL` (`reports/raw/hygiene/<host>/sudoers.txt`); declared `security.sudo.wheelNeedsPassword = false` in `dendritic-modules/users/_src/michael/common/default.nix:45`; `getent group wheel` → `wheel:x:1:michael` everywhere (single member).
- **Recommendation:** intended for a single-user fleet, but on servers (aether, andromeda) consider `security.sudo.wheelNeedsPassword = true` so compromised user sessions cannot silently escalate (verify option name before applying).

---

## Host sections

### meridian (local workstation, tailnet 100.93.234.2, LAN 192.168.1.5)
- **Patch level:** `27.05.20261216.dirty`, current-system built 2026-12-24 22:33, 15 generations (130–144). No auto-upgrade timer. (HY-03, HY-17)
- **sshd:** `PasswordAuthentication yes`, `KbdInteractiveAuthentication yes`, `PermitRootLogin prohibit-password`, `MaxAuthTries 6`, `LoginGraceTime 120`, `X11Forwarding no` (HY-01). Raw: `raw/hygiene/meridian/sshd-T.txt`.
- **Firewall:** nft accept: tcp 22/5353/8081, udp 5353/41641/51821, trusted `tailscale0`+`lo`, icmp echo; end of chain `nixos-fw-log-refuse`. Listeners: sshd `:22`, systemd-resolve `:5355` (LLMNR, firewalled — HY-13), tailscaled on tailscale0, ncps `127.0.0.1:8642`, various loopback-only user apps (qemu, adb, Discord, java). Declared 8081 has no listener (HY-09). Raw: `raw/hygiene/meridian/nft.ruleset`, `ss-tlnp-root.txt`.
- **Users/sudo:** root `L` (locked), michael `P` (password set 2024-01-14), all system users `nologin`+`L`; duplicate uid 60582 (HY-07); wheel=`michael`, sudo NOPASSWD (HY-18); no world-writable files in /etc outside `/etc/nixos2` (HY-05). `/etc/shadow` root:shadow 640, `/root` 700, `/tmp` 1777 (normal).
- **Timers/services:** no upgrade/fail2ban/sshguard timers (HY-03, HY-04); running: docker, cups, tailscale, netbird, ncps, gdm.
- **Lynis:** index **63**, 1 warning (AUTH-9208 duplicate UID), 28 suggestions (HY-15). Raw: `raw/hygiene/meridian/lynis.log`, `lynis-report.dat`.
- **Vulnix:** 139 pkgs / 665 CVEs (44 crit, 230 high, 316 med, 75 low). Top 10: CVE-2021-35047 (9.9, network-3.2.9.0*), CVE-2021-35049 (9.9, network-3.2.9.0*), CVE-2021-28794 (9.8, ShellCheck-0.11.0*), CVE-2026-111497 (9.8, brotli-1.2.1), CVE-2026-58521 (9.8, cargo), CVE-2026-14363 (9.8, cargo), CVE-2022-32221 (9.8, curl-0.4.49*), CVE-2024-52533 (9.8, glib-0.22.11*), CVE-2026-5450 (9.8, glibc-2.42), CVE-2026-27143 (9.8, go bootstrap) — *likely name-collision false positives (HY-14). Raw: `raw/hygiene/meridian/vulnix.json`.

### aether (Hetzner VPS, public 138.199.154.23 — internet-facing)
- **Patch level:** `27.05.20261129.e713fda`, built 2026-12-06 (19 days stale), **only 1 generation (157)** — no rollback possible (HY-03).
- **sshd:** hardened — `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PermitRootLogin prohibit-password` — but via the srvos module, not the fleet repo (HY-01 evidence). Raw: `raw/hygiene/aether/sshd-T.txt`.
- **Firewall:** accept tcp 22/25/465/587/993, podman1 tcp 4848/8080, podman* 53, udp 3478/41641/51821, trusted tailscale0; plus podman DNAT 443→10.89.0.8:443 and UDP 21820 (pangolin, declared). Listeners without explicit rules: netbird `*:33073/:8081/:9090` (HY-12), stalwart `:4848` (podman1-only rule), nginx `:8080` (podman1-only rule). Raw: `raw/hygiene/aether/nft.ruleset`, `ss-tlnp-root.txt`.
- **Users/sudo:** root `L`, michael `P` (2026-09-08), orphaned `/home/deploy` uid 991 (HY-08); wheel=`michael` NOPASSWD (HY-18). No world-writable files/dirs in /etc. `/etc/shadow` root:shadow 640.
- **Timers/services:** no upgrade/fail2ban/sshguard (HY-03, HY-04). Services: stalwart (mail), netbird-server, nginx, podman containers (pangolin, headscale, vaultwarden), tailscale, acme.
- **Lynis:** index **60**, **0 warnings**, 29 suggestions (ran ~25 min — slowest host). Host-specific highlights: BOOT-5122 (set a GRUB boot-loader password — relevant for a physical-access-risk VPS), HTTP-6710/6714 (nginx TLS/error_log hygiene), FILE-7524 (restrict file permissions), plus the fleet-common ones (auditd ACCT-9628, FIM FINT-4350, external logging LOGG-2154, malware scanner HRDN-7230, unused protocols NETW-3200). FIRE-4590 is a false positive (nftables present, lynis doesn't detect it). Raw: `raw/hygiene/aether/lynis.log`, `lynis-report.dat`.
- **Vulnix:** on-host `vulnix --system` **failed** (`DeriverLookupError: Cannot determine deriver for path /run/current-system` — the system `.drv` is absent from aether's store because deploy-rs copies outputs without derivers; `nix derivation show` also fails: "does not have a known deriver"; raw: `raw/hygiene/aether/vulnix-onhost-attempt.stderr.log`). Workaround: vulnix 1.12.5's own matching engine (`Derive.check` → `NVD.affected`, same code path as `vulnix --system`) driven centrally on meridian against aether's runtime closure (`nix-store -qR /run/current-system`, 1055 paths → 612 package derivations) with the warm NVD cache — raw: `raw/hygiene/aether/vulnix.json`, `vulnix-driver-stats.txt`. **Coverage caveat:** this scans the *runtime* closure only; the other three hosts were scanned with `vulnix --system`, which additionally walks the system deriver's full *derivation* (build-time) closure — so aether's counts are not directly comparable and likely undercount build-time-only packages. Result: **26 packages / 63 distinct CVEs: 7 critical / 25 high / 28 medium / 3 low**. Top 10: CVE-2026-111497 (9.8, brotli-1.2.1-lib), CVE-2026-5450 (9.8, glibc-2.42-103), CVE-2023-28115 (9.8, snappy-1.2.2), CVE-2023-41330 (9.8, snappy-1.2.2), CVE-2026-133557 (9.8, unbound-1.26.2-lib), CVE-2026-133569 (9.8, unbound-1.26.2-lib), CVE-2026-27820 (9.8, zlib-1.3.2/1.4), CVE-2026-66032 (8.8, libssh2-1.11.1), CVE-2026-55200 (8.1, libssh2-1.11.1), CVE-2026-16554 (7.8, cjson-1.7.19). Note `unbound` and `libssh2` are directly internet-relevant on this host (HY-14).

### andromeda (home server, k3s node, tailnet 100.109.225.26, LAN 192.168.1.139)
- **Patch level:** `27.05.20261216.dirty`, built 2026-12-25 00:50 (current), 3 generations (576–578) (HY-17).
- **sshd:** `PermitRootLogin yes` (declared, HY-02), `PasswordAuthentication yes`, `KbdInteractiveAuthentication yes` (HY-01). Raw: `raw/hygiene/andromeda/sshd-T.txt`.
- **Firewall:** accept tcp 22/2379/2380/5353/6443/8081/8123/10250/30089, udp 5353/8472/41641/51821, trusted cni0/flannel.1/tailscale0/podman*; k3s API `:6443` and kubelet `:10250` listening as declared; ncps `*:8501` (HY-10); LLMNR `:5355` firewalled (HY-13); declared-but-unused 2379/2380/8081/8123/30089 (HY-09). Note: `hosts/andromeda/home-assistant.nix` sets `networking.nftables.enable = false` (legacy iptables-nft backend) and `networking.firewall.checkReversePath = "loose"` — weakens anti-spoofing; declared for Thread routing. Raw: `raw/hygiene/andromeda/nft.ruleset`.
- **Users/sudo:** root `L`, michael `P` (2024-06-26), nix-builder `L` (uid 1001, nologin? shell=bash but locked); wheel=`michael` NOPASSWD (HY-18). No world-writable files in /etc.
- **Timers/services:** no upgrade/fail2ban/sshguard (HY-03, HY-04). Services: k3s-server, containerd, ncps, tailscale, netbird, podman (aardvark-dns).
- **Lynis:** index **62**, 0 warnings, 28 suggestions (HY-15). Raw: `raw/hygiene/andromeda/lynis.log`, `lynis-report.dat`.
- **Vulnix:** 101 pkgs / 325 CVEs (22 crit, 112 high, 165 med, 26 low). Top 10: CVE-2021-35047 (9.9, network-3.2.9.0*), CVE-2021-35049 (9.9, network-3.2.9.0*), CVE-2021-28794 (9.8, ShellCheck-0.11.0*), CVE-2026-111497 (9.8, brotli-1.2.1), CVE-2026-58521 (9.8, cargo), CVE-2026-14363 (9.8, cargo), CVE-2022-32221 (9.8, curl-0.4.49*), CVE-2026-5450 (9.8, glibc-2.42), CVE-2026-27143 (9.8, go bootstrap), CVE-2024-23741 (9.8, hyper-1.9.0) — *likely false positives (HY-14). Raw: `raw/hygiene/andromeda/vulnix.json`.

### zenith (main workstation / remote builder, tailnet 100.109.203.141)
- **Patch level:** `27.05.20261206.f13cc22`, built 2026-12-14 (11 days), 3 generations (1709–1711) (HY-03).
- **sshd:** `PasswordAuthentication yes`, `KbdInteractiveAuthentication yes`, `PermitRootLogin prohibit-password` (HY-01). Raw: `raw/hygiene/zenith/sshd-T.txt`.
- **Firewall:** accept tcp 22/5353/8081/27015/27036/27037/27040 (Steam/game ports), udp 5353/10400/10401/27015/27031-27035/27036/41641/51821, trusted tailscale0 (+ tcp 8080 on tailscale0 for llama, HY-11), libvirt virbr0 rules; listeners: sshd `:22`, LLMNR `:5355` (HY-13), llama-server `100.109.203.141:8080` (HY-11), dnsmasq `192.168.122.1:53` (libvirt). Declared 8081 unused (HY-09). Raw: `raw/hygiene/zenith/nft.ruleset`.
- **Users/sudo:** root `L`, michael `P` (2023-11-12), nix-builder `L`, duplicate uid 60582 (HY-07); `/etc/nix` mode 1777 (HY-06); wheel=`michael` NOPASSWD (HY-18).
- **Timers/services:** no upgrade/fail2ban/sshguard (HY-03, HY-04).
- **Lynis:** index **62**, 1 warning (AUTH-9208 duplicate UID — confirms HY-07 on zenith), 26 suggestions (HY-15). Raw: `raw/hygiene/zenith/lynis.log`, `lynis-report.dat`.
- **Vulnix:** 141 pkgs / 684 CVEs (52 crit, 236 high, 320 med, 76 low). Top 10: CVE-2021-35047 (9.9, network-3.2.9.0*), CVE-2021-35049 (9.9, network-3.2.9.0*), CVE-2021-28794 (9.8, ShellCheck-0.11.0*), CVE-2026-111497 (9.8, brotli-1.2.1), CVE-2026-14363 (9.8, cargo), CVE-2026-58521 (9.8, cargo), CVE-2022-32221 (9.8, curl-0.4.49*), CVE-2026-147130 (9.8, firefox-161.0.1/thunderbird-161.0), CVE-2026-147121 (9.8, firefox/thunderbird), CVE-2026-147124 (9.8, firefox/thunderbird) — *likely false positives (HY-14). Raw: `raw/hygiene/zenith/vulnix.json`.

---

## Not run / gaps

- `chkrootkit`, `rkhunter` — not run: removed from nixpkgs (unmaintained upstream); known gap per scope.md (HY-16).
- vulnix on aether, on-host — **not run (failed)**: `vulnix.nix.DeriverLookupError: Cannot determine deriver for path /run/current-system` (system `.drv` absent from aether's store; deploy-rs copies outputs without derivers; `nix derivation show` → "does not have a known deriver"). Raw: `raw/hygiene/aether/vulnix-onhost-attempt.stderr.log`. A first `-R --from-file` workaround also yielded an empty scan (vulnix 1.12.5 bug: non-JSON `--from-file` never calls `populate_store`). Final workaround: vulnix's matching engine driven centrally against aether's runtime closure — see Method notes and aether host section; **coverage limited to the runtime closure** (build-time derivation closure not enumerable on aether).
- vulnix default NVD mirror — failed on meridian: `requests.exceptions.ConnectionError: HTTPSConnectionPool(host='nvd.nist.gov', port=443): Read timed out` (vulnix hard-codes a 10 s read timeout; 58 MB 2026 feed). Worked around with a local curl-downloaded mirror (see Method notes).
- `nft` via plain `sudo nft` — failed on all hosts: `sudo: nft: command not found` (sudo PATH lacks the store path). Worked around by resolving `nix build nixpkgs%nftables --no-link --print-out-paths` per host and invoking `<path>/bin/nft` under sudo.
- UDP port scanning — out of scope for this area (TCP-only active scanning authorized per scope.md); UDP exposure assessed from local `ss -ulnp` + nft rulesets only.
- homeassistant, voyager, hyperion, hyperion-1, callisto, david, pixel-10a, samsung-s21 — not scanned per scope.md (network-only / offline / unreachable).

## Raw artifact index

`reports/raw/hygiene/<host>/` per host (meridian, aether, andromeda, zenith):
`patchlevel.txt`, `timers.txt` + `timers-filtered.txt`, `sshd-T.txt` + `sshd-T-filtered.txt`, `nft.ruleset` (+`nft.stderr`), `ss-tlnp.txt`/`ss-tlnp-root.txt`, `ss-ulnp.txt`/`ss-ulnp-root.txt`, `passwd.txt`, `passwd-status.txt`, `sudoers.txt`, `wheel.txt`, `perm-ls.txt`, `etc-worldwritable-files.txt`, `etc-worldwritable-dirs.txt`, `services-all.txt`, `services-running.txt`, `bruteforce-status.txt`, `lynis.log`, `lynis-report.dat`, `vulnix.json`, `vulnix.stderr.log`. aether additionally has `vulnix-onhost-attempt.{json,stderr.log}` (failed on-host run), `vulnix-workaround-empty.*` (failed `--from-file` attempt), `vulnix-driver-stats.txt`, `vulnix-drvlist-stats.txt`. Shared tooling: `raw/hygiene/_tools/`.
