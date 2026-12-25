# Compromise check — already-compromised / persistence & drift checker

Audit date: 2026-12-25. Scope: meridian (local), aether, andromeda, zenith (via ssh). Read-only.
Raw outputs: `reports/raw/compromise-check/<host>/`.

Method: runtime state (systemd units, cron, SSH keys, ld.so.preload, SUID/SGID, kernel modules,
recent /etc edits, users, generations) cross-checked against declared config in `/etc/nixos`
(`hosts/<host>/`, `dendritic-modules/`). On NixOS, undeclared running state is a compromise signal.

Tooling gap (finding, applies fleet-wide): `chkrootkit` and `rkhunter` are removed from nixpkgs
(unmaintained upstream) — not run; manual indicators only (see CC-01).

---

## Findings summary

| ID | Severity | Scope | Title | Status |
|----|----------|-------|-------|--------|
| CC-01 | medium | fleet | No rootkit scanner available in nixpkgs (chkrootkit/rkhunter removed) | open |
| CC-02 | high | meridian | Undeclared user service `freenet.service`: hand-written unit, auto-update, crash-looping, external P2P endpoints | open |
| CC-03 | low | meridian | Residual undeclared k3s agent state in /var/lib/rancher/k3s (no unit, not running) | open |
| CC-04 | low | meridian | Stopped docker container with published port 0.0.0.0:8333 (seaweedfs, exited 5 months ago) | open |
| CC-05 | info | meridian | Declared firewall port 8081 has no listener (declared-but-unused drift) | open |
| CC-06 | low | meridian | `ib_core` kernel module loaded, unused, not declared, no RDMA hardware | open |
| CC-07 | low | meridian, zenith, andromeda | SSH password + kbd-interactive auth enabled (aether hardened); shared fleet key for root+michael | open |
| CC-08 | info | meridian | Android SDK emulator (avd s21) running with qemu/netsimd listeners on 0.0.0.0 | open |
| CC-09 | info | meridian | Manual WireGuard profile `wg0.nmconnection` outside declared VPN tooling | open |
| CC-10 | info | meridian | Running generation built from dirty jj working copy; repo changed after last build | open |
| CC-11 | low | aether | Mass SSH brute-force from 40+ IPs (18,988 failed/30d); no fail2ban/sshguard declared | open |
| CC-12 | info | fleet (aether, andromeda, zenith) | Historical SSH logins from offline hosts hyperion / hyperion-1 | open |
| CC-13 | low | aether | pangolin tunnel repeated 401s (1,248 warnings/7d); stalwart MTA hook errors (184/7d) | open |
| CC-14 | info | aether | Manual stalwart migration via sudo incl. hand-written config.json — drift risk | open |
| CC-15 | info | aether | Stalwart admin API binds 0.0.0.0:4848; restricted only by nftables | open |
| CC-16 | medium | zenith | nix-builder authorized key drift: deployed key ≠ declared key; live auth failures | open |
| CC-17 | medium | zenith | Hand-dropped /root/.ssh/authorized_keys grants root SSH outside declarative config | open |
| CC-18 | low | andromeda | PermitRootLogin yes + PasswordAuthentication yes (declared); root password locked | open |
| CC-19 | info | zenith | Stale root-owned repo snapshot in /var/tmp/nixos (2026-11-24) | open |

---

## meridian

### CC-02 — Undeclared user service `freenet.service` (high)

- **Evidence**: `journalctl -p err --since '7 days ago'` dominated by
  `(freenet)[...]: freenet.service: Failed at step EXEC spawning /home/michael/.local/bin/freenet: No such file or directory`
  repeating every ~10 s (raw: `raw/compromise-check/meridian/journal-err-7d.txt`).
  `systemctl --user status freenet` → `Loaded: loaded (/home/michael/.config/systemd/user/freenet.service; enabled)`,
  `Active: activating (auto-restart)`, `ExecStart=/home/michael/.local/bin/freenet network` (raw: `freenet-status.txt`, `freenet-show.txt`).
- The unit file is a **regular file** in `~/.config/systemd/user/` while every other user unit there is a
  home-manager symlink into `/nix/store/...-home-manager-files/` — i.e. it was dropped in by hand, outside
  any declared config (raw: `user-systemd-dir.txt`, `user-systemd-regular-files.txt`). `grep -ri freenet /etc/nixos --include='*.nix'`
  returns **nothing** — not declared in the flake.
- Enabled since **2026-02-08** (`default.target.wants/freenet.service` symlink mtime), unit file last edited
  **2026-03-21** (raw: `freenet-mtimes.txt`). A `.bak` copy sits next to it.
- Unit features a **self-update mechanism**: `ExecStopPost=-/bin/sh -c '[ "$EXIT_STATUS" = "42" ] && /home/michael/.local/bin/freenet update --quiet || true'`
  plus `Restart=always`, `RestartSec=10` (raw: `freenet-unit-content.txt`).
- The ExecStart binary **does not exist**; the node crash-loops continuously: 12,461 `Failed at step EXEC`
  in the last 5 days, 2,069,612 total journal lines for the unit (raw: `freenet-crashcount-5d.txt`, `freenet-journal-first.txt`).
- The node **actively ran until 2026-04-07** (peer-connection logs in `~/.local/state/freenet/`, raw: `freenet-log-peek.txt`).
  `~/.local/bin/` now contains only `fdev` — an ELF binary whose strings include `freenet`, `freenet-core`,
  `freenet-executor-` (sha256 `602aa254…4cd6fa90`, mtime 2026-04-07 17:01) — apparently the same binary renamed,
  which is what broke the unit (raw: `fdev-elf.txt`, `fdev-strings.txt`, `local-bin-listing.txt`).
- Config (`~/.config/freenet/config.toml`, redacted raw: `freenet-config-redacted.txt`): P2P node on
  `0.0.0.0:56656`, WS API on `0.0.0.0:7509`, **telemetry enabled** to `http://nova.locut.us:4318`;
  `gateways.toml` (redacted raw: `freenet-gateways-redacted.txt`) peers with `nova.locut.us:31337` and
  `vega.locut.us:31337` (public keys present, values not copied here).
- **Assessment**: matches the classic persistence pattern (user-level unit, enabled at login, auto-updating
  binary, outbound connections to external infrastructure). It is *likely* a user-installed experiment
  (Locutus "freenet" P2P node) given the hand-tuned comments and logs — **verify with the user**. If the user
  does not recognize it, treat as compromise: the auto-update path would silently re-install whatever the
  gateways serve.
- **Recommendation**: confirm ownership with the user. If unwanted: `systemctl --user disable --now freenet.service`,
  remove `~/.config/systemd/user/freenet.service{,.bak}`, `~/.config/freenet/`, `~/.local/share/freenet/`,
  `~/.local/state/freenet/`, and identify what `~/.local/bin/fdev` is before deleting. If wanted: declare it
  properly (home-manager `systemd.user.services` + pinned package) and disable telemetry. Also block/restrict
  outbound to `locut.us` pending verification.

### CC-03 — Residual undeclared k3s agent state (low)

- **Evidence**: `sudo find / -xdev -perm /6000 ...` surfaced SUID files under
  `/var/lib/rancher/k3s/agent/containerd/.../snapshots/*/fs/usr/bin/{su,mount,passwd,...}`; `ls /var/lib/rancher/k3s/`
  shows `agent` (mtime 2026-04-25) and `data` (raw: `suid-sgid.txt`, `k3s-units.txt`).
- No `k3s*` unit exists in `systemctl list-unit-files` and none is running; meridian's declared modules
  (`hosts/meridian/default.nix`) include no k3s node module — only `k8s-cluster-administration` (kubeconfig client).
- **Recommendation**: leftover from an undeclared k3s agent run (last active ~April 2026). If not needed,
  `sudo rm -rf /var/lib/rancher/k3s` after confirming no workload depends on it; otherwise declare it.

### CC-04 — Stopped docker container with published port (low)

- **Evidence**: `sudo docker ps -a` → `933b96ff9428 chrislusf/seaweedfs:latest ... Exited (255) 5 months ago`
  with `0.0.0.0:8333->8333/tcp` published; network `opensourcelaw-s3-seaweedfs_default` (bridge `br-c6c5821394bf`) exists but is DOWN
  (raw: `docker-ps-a.txt`, `docker-networks.txt`, `ip-br-addr.txt`).
- Not running, so not an active persistence vector; residual undeclared state (docker is declared on meridian,
  this container is not part of any declared config). Note `:latest` tag and old exit code 255.
- **Recommendation**: `docker rm` the container/network if unused; pin image digests if kept.

### CC-05 — Declared firewall port 8081 unused (info)

- **Evidence**: `hosts/meridian/configuration.nix` sets `networking.firewall.allowedTCPPorts = [ 8081 ]`;
  `ss -tulpn` shows **no listener on 8081** (raw: `port-8081.txt`, `ss-tulpn.txt`).
- **Recommendation**: remove the port from the firewall allowlist or document what it is for (verify option name before applying).

### CC-06 — `ib_core` module loaded, unused, undeclared (low)

- **Evidence**: `lsmod` → `ib_core 647168 0` (loaded, used by 0); no rdma units
  (`systemctl list-units | grep -i rdma` empty); declared `boot.kernelModules = [ "kvm-amd" ]` only
  (raw: `lsmod.txt`, `rdma-units.txt`, `hosts/meridian/configuration.nix`).
- Laptop (Lenovo Yoga) has no RDMA hardware; nothing in the declared config loads InfiniBand modules.
- **Recommendation**: identify what loaded it (`journalctl -b | grep -i -E 'ib_core|rdma'`, check udev rules from
  installed packages); blacklist via `boot.kernelModules`/`boot.blacklistedKernelModules` if unneeded (verify option name before applying).

### CC-07 — SSH auth posture (low; verify on other hosts)

- **Evidence**: `grep -E 'PermitRootLogin|PasswordAuthentication|...' /etc/ssh/sshd_config` →
  `KbdInteractiveAuthentication yes`, `PasswordAuthentication yes`, `PermitRootLogin prohibit-password`
  (raw: `sshd-config-effective.txt`). `/etc/ssh/authorized_keys.d/{michael,root}` both contain the **same**
  ed25519 key `SHA256:JJ6TObFufEYCMeeU+TnLTMzzTgalNQZCWp5HpHNALLo` (`home@michael-graversen.dk`) — declared in
  `dendritic-modules/users/_src/michael/common/default.nix:41` and `users/_src/root/common.nix` (raw: `etc-ssh-akd.txt`).
  No `authorized_keys` under `/root` or `/home` (raw: `authorized-keys-paths.txt`).
- `passwd -S`: root `L` (locked), michael `P` (password set) — so password SSH auth is a live brute-force surface
  whenever sshd is reachable (meridian is a laptop; check aether especially).
- **Recommendation**: set `services.openssh.settings.PasswordAuthentication = false` (and `KbdInteractiveAuthentication = false`)
  fleet-wide where key auth suffices (verify option name before applying); consider separate root key or disabling root SSH.

### CC-08 — Android emulator running (info)

- **Evidence**: `ss -tulpn` shows `netsimd` (pid 620597) and `qemu-system-x86_64 -avd s21` (pid 620466) from
  `/nix/store/...-android-sdk-emulator-37.4.2/...`, started by michael 2026-12-23 22:59, listening on multiple
  `0.0.0.0` UDP ports and `[::1]:5554/5555/8554` etc. (raw: `ss-tulpn.txt`, `unknown-processes.txt`).
- User dev tooling (Android emulator for "s21"), not declared in the host config; exposes emulator ports on all interfaces.
- **Recommendation**: none required if intentional; be aware emulator consoles (5554/5555) are unauthenticated by default.

### CC-09 — Manual WireGuard profile (info)

- **Evidence**: `/etc/NetworkManager/system-connections/wg0.nmconnection` (mtime 2025-03-12) among ~30 WiFi profiles
  (raw: `nm-connections.txt`). No `wg` interface currently up (`ip -br addr`, raw: `ip-br-addr.txt`); declared VPNs are
  tailscale/netbird/pangolin.
- **Recommendation**: confirm the wg0 profile is still wanted; remove stale VPN profiles containing keys.

### CC-10 — Running generation built from dirty working copy (info)

- **Evidence**: `/run/current-system` → `nixos-system-meridian-27.05.20261216.dirty`; generations system-130…144 all
  `*.dirty` labels, latest system-144 built 2026-12-24 22:33; repo files (e.g. `hosts/*/default.nix`) modified
  2026-12-24 22:45, i.e. **after** the last build (raw: `nix-profiles.txt`).
- **Recommendation**: commit/pin the working copy before deploying so running state is reproducible from the repo;
  re-deploy to close the repo↔running gap.

### meridian — checks that came back clean

- All 124 enabled system units resolve into the **running system closure** (0 drift candidates; raw: `enabled-storepaths-not-in-closure.txt` — empty).
  No regular (non-symlink) files in `/etc/systemd/system`; all symlinks point into `/nix/store` or `/etc/static`.
- Running services (37) all correspond to declared modules (docker, earlyoom, gazed, ncps-upload, ncro, netbird-mgrlab, tailscaled, …; raw: `running-services.txt`).
- **No cron daemon installed** (no cronie/fcron units, no processes, no `/etc/cron.*` or `/var/spool/cron`) — cron persistence vector absent (raw: `cron-units.txt`, `cron-dirs.txt`).
- No `/etc/ld.so.preload`, no `/etc/profile.d`; `/etc/bashrc`, `/etc/profile`, `/etc/inputrc`, `/etc/ssh/sshd_config` all share mtime 2026-12-24 22:33:38 = last nixos-rebuild activation, not manual edits (raw: `preload-profile.txt`).
- SUID/SGID outside `/nix/store`: only inside container overlay filesystems (docker/podman/k3s image content) — no host-rootfs SUID outside the standard `/run/wrappers/bin` set (su, sudo, mount, umount, newgrp, sg, fusermount3; raw: `suid-sgid.txt`, `run-wrappers.txt`).
- Root user units (`/root/.config/systemd/user/`) are all home-manager symlinks — clean (raw: `root-user-systemd.txt`).
- sshd journal 30d: 21 lines, **zero** Failed/Accepted/Invalid events (raw: `sshd-journal-30d.txt`). sudo journal 30d: no authentication failures (the 5 grep hits were commands *about* `*.failed` files; raw: `sudo-failed.txt`).
- `last -x`: boots/crashes consistent with a workstation (crashes nov 3/14/30; current boot dec 19, kernel 7.3.8-zen1) (raw: `last-x.txt`).
- Executables in /tmp are dev-tooling artifacts (devenv/opencode); `/var/tmp` and `/dev/shm` have none; hidden files in /etc are standard NixOS markers (`.clean`, `.pwd.lock`, `.updated`) (raw: `tmp-executables.txt`, `etc-hidden.txt`).
- Established connections: LAN hosts, tailnet peers, Cloudflare/GitHub/Google (audit tooling + emulator); no unexpected remote IPs (raw: `established-peers.txt`).
- tailscale status matches scope.md fleet inventory exactly (raw: `tailscale-status.txt`).

### meridian — not run

- `crontab -l` — cronie not installed (no cron daemon on this host).
- `chkrootkit` / `rkhunter` — removed from nixpkgs (CC-01).
- `file` — not installed; used `od`/`grep -a` on the binary instead.
- `netbird` CLI — not in PATH (service `netbird-mgrlab.service` runs; CLI not shipped in PATH).

## aether

### CC-11 — Mass SSH brute-force, no automated blocking (low)

- **Evidence**: `journalctl -u sshd --since '30 days ago'` = 103,751 lines; **18,988** Failed/Invalid events
  vs **81** Accepted (raw: `raw/compromise-check/aether/partB-logs.txt`, `sshd-aggregates.txt`).
  Top source IPs: `195.178.110.228` (716), `2.57.121.112` (618), `2.57.121.25` (583), `202.165.25.8` (516),
  `193.47.62.149` (516), … 40+ distinct IPs. Invalid usernames include `admin` (3,987), `ubuntu` (1,819),
  `user` (1,554), `claude` (189), `codex` (109), `pakchoi` (105), `mgrlab` (57) — i.e. dictionaries tuned to
  AI-agent tooling and the site name. Today (dec 25) `maximum authentication attempts exceeded for root from
  78.155.66.30` and `74.225.156.91` — attackers actively brute-forcing **root publickey**.
- **All 81 Accepted logins in 30d came from `100.93.234.2` (meridian tailnet IP)** as `michael` (42) and `root` (38),
  all `publickey` with the declared fingerprint `SHA256:JJ6TOb…ALLo`. Zero Accepted from any other IP, zero
  Accepted password/keyboard-interactive, zero Failed against valid users. `PasswordAuthentication no`,
  `KbdInteractiveAuthentication no`, `PermitRootLogin prohibit-password` (raw: `partA-persistence.txt`).
- No `fail2ban`/`sshguard`/`endlessh` anywhere in the repo (grep over `hosts/` + `dendritic-modules/`).
- **Recommendation**: key-only auth is holding; add automated blocking — `services.fail2ban.enable = true` with an
  sshd jail, or nftables `ct state new` rate-limiting on port 22 (verify option name before applying). Consider
  moving sshd off port 22 or behind the tailnet only, given the public IP.

### CC-12 — Historical logins from offline hosts hyperion / hyperion-1 (info, fleet)

- **Evidence**: `last -F` on **aether**: `michael pts/0 100.84.135.4 Fri Sep 18 11:25:29 2026`;
  on **andromeda**: `michael pts/0 100.104.178.97 Thu Dec 17 13:35` (sshd Accepted aggregate confirms);
  on **zenith**: `michael pts/0 100.104.178.97` dec 9 (×2) and dec 17 (raw: `partB-logs.txt` /
  `sshd-aggregates.txt` per host).
- `100.84.135.4` = **hyperion**, `100.104.178.97` = **hyperion-1** — both listed in scope.md as
  offline/unmanaged (tailscale: hyperion last seen 63d ago, hyperion-1 4d ago). All logins used the declared
  fleet key as `michael`. All other logins on all hosts are from `100.93.234.2` (meridian).
- Same pattern on three hosts = fleet hygiene issue (stale tailnet members retaining SSH trust), not compromise.
- **Recommendation**: confirm hyperion/hyperion-1 were authorized fleet members at the time; review tailnet
  ACLs and remove decommissioned hosts from trust stores (tailnet ACLs + `authorized_keys.d`).

### CC-13 — pangolin 401s and stalwart MTA hook errors (low)

- **Evidence**: `journalctl -p warning --since '7 days ago'` → 1,248 warnings from `tunnel-pangolin`
  (`Error [AxiosError]: Request failed with status code 401`, dec 20) and 184 from `stalwart`
  (`MTA hook error`, dec 18) (raw: `partB-logs.txt`, `warnings-sample.txt`).
- Not compromise indicators, but availability/integrity signals on the internet-facing mail + tunnel stack:
  the pangolin/gerbil tunnel is failing authenticated requests, and the declared `laya-mta-mailtag` MTA hook
  (see `hosts/aether/mailserver.nix`, `inputs.laya-mta-mailtag`) is erroring — mail filtering may not be applied.
- **Recommendation**: check pangolin/gerbil secrets and reachability config (`hosts/aether/containers/pangolin/`),
  and the MTA hook configuration in `hosts/aether/mailserver.nix`; verify mail flow end-to-end.

### CC-14 — Manual stalwart migration outside declarative config (info)

- **Evidence**: sudo journal 30d shows a hand-run migration: `stalwart-migrate prepare/verify/run --final …`,
  `systemctl stop/start stalwart`, `userdel stalwart-16`, and **`tee /var/lib/stalwart/config.json`**
  (raw: `partB-logs.txt`, "sudo top commands").
- Writing the mail server's `config.json` by hand outside the NixOS module risks drift between declared
  (`hosts/aether/mailserver.nix`) and live state.
- **Recommendation**: verify the post-migration stalwart config is fully generated by `mailserver.nix`
  (diff live `/var/lib/stalwart/config.json` against the module output); re-deploy to close any gap.

### CC-15 — Stalwart admin API binds all interfaces (info)

- **Evidence**: `ss -tulpn` → `stalwart` listening on `0.0.0.0:4848` (admin HTTP API; declared in
  `hosts/aether/mailserver.nix:88` as `http = listener "http" "0.0.0.0:4848"`), while the firewall only opens
  4848 on `podman1` (`mailserver.nix:218`) (raw: `partC-network.txt`).
- Socket-level exposure on the public interface; protection depends entirely on nftables staying correct.
- **Recommendation**: bind the admin listener to `podman1`/localhost instead of `0.0.0.0` (verify option name
  before applying); keep the podman1-only firewall rule as defense in depth.

### aether — checks that came back clean

- All enabled system units resolve into the running closure (only artifact: `getty@.service` template with empty
  FragmentPath — not a real unit); no regular files in `/etc/systemd/system`; no non-store symlink targets
  (raw: `partA-persistence.txt`). Running services (25) all declared: netbird-server/mgrlab, nginx (netbird
  dashboard, declared `netbird.nix:140`), podman-tunnel-{gerbil,pangolin,traefik,vaultwarden}, stalwart, ncro,
  tailscaled, qemu-guest-agent (declared `hosts/aether/configuration.nix`), sshd + system basics. **0 failed units.**
- User units (michael + root): all home-manager symlinks, **no hand-dropped regular files** (unlike meridian's freenet).
- No cron daemon; no `/etc/ld.so.preload`, no `/etc/profile.d`; rc file mtimes all 2026-12-06 20:05 = last activation.
- authorized_keys: only `/etc/ssh/authorized_keys.d/{michael,root}` with the single declared key; `AuthorizedKeysFile
  /etc/ssh/authorized_keys.d/%u` only.
- SUID/SGID outside store: only podman container overlay content (`/var/lib/containers/storage/overlay/...`);
  `/run/wrappers` standard set. `/tmp`, `/var/tmp`, `/dev/shm`: **no executables**. No world-writable files in /etc.
  `/root` contains only `.bash_history` (sep 18), `known_hosts`, `.nix-channels`.
- Listeners all declared: sshd:22, stalwart 25/465/587/993/4848, nginx :8080 (netbird dashboard), netbird-server
  3478/udp + 8081/9090/33073 + 127.0.0.1:9000, conmon/gerbil 80/443/21820/51820 (pangolin stack), aardvark-dns
  (podman DNS), tailscaled 41641, ncro 127.0.0.1:8642 (raw: `partC-network.txt`).
- Static routes to `185.12.64.1/2` are **proto dhcp** (pushed by Hetzner DHCP option 121 — storage-box network,
  matches declared restic storagebox backup in `hosts/aether/backup.nix`); not manual drift.
- podman ps -a: exactly the 4 declared tunnel containers, all `Up 2 weeks`; docker not installed.
- Established connections: meridian/andromeda tailnet IPs, Cloudflare/Hetzner IPv6 (mail MX + tunnel traffic) — nothing unexpected.
- sudo: **no authentication failures** in 30d. Reboots: clean planned reboot nov 5 (6.18.48→6.18.60); current boot
  nov 5 (~50d uptime). Running system `nixos-system-aether-27.05.20261129.e713fda` — **clean git ref, not dirty**;
  single deploy-rs generation (system-157).
- tailscale status consistent with scope.md inventory.

### aether — not run

- `crontab -l` — cronie not installed. `chkrootkit`/`rkhunter` — removed from nixpkgs (CC-01).
- `docker ps -a` — docker not installed on aether (podman used; captured instead).

## andromeda

### CC-18 — PermitRootLogin yes + PasswordAuthentication yes (low)

- **Evidence**: sshd effective config on andromeda: `PermitRootLogin yes`, `PasswordAuthentication yes`,
  `KbdInteractiveAuthentication yes` (raw: `raw/compromise-check/andromeda/partA-persistence.txt`).
  `PermitRootLogin = "yes"` is **declared** in `hosts/andromeda/configuration.nix` (`services.openssh.settings`);
  password auth is the NixOS default. `passwd -S root` → `L` (locked, since 2024-06-26) so root *password*
  login cannot succeed, but root *key* login is permitted and michael (`P`) can log in by password over
  LAN/tailnet (raw: `partA-persistence.txt`).
- **Recommendation**: set `PermitRootLogin = "prohibit-password"` and
  `services.openssh.settings.PasswordAuthentication = false` (verify option name before applying);
  key auth is already deployed fleet-wide.

### andromeda — investigated and cleared

- **"supercronic running /tmp/crontab"** (seen in `ps aux`): process tree shows `supercronic` → `/sbin/tini -- /entrypoint.sh`,
  i.e. it runs **inside the ncps container** (podman) — the declared binary-cache server
  (`hosts/andromeda/ncps.nix`) runs its own internal cron scheduler (journal: `ncps-wrapper … "cron setup complete",
  "adding a cronjob for LRU"`). `/tmp/crontab` exists only in the container's mount namespace, not on the host.
  No host-level cron daemon exists. Not a finding (raw: `supercronic-investigation.txt`).
- Reboot dec 25 00:41→00:50 was **manual and planned**: sudo journal shows `COMMAND=reboot now` by michael,
  kernel 6.18.59→6.18.68, clean `shutdown` entry in wtmp (raw: `partB-logs.txt`). Historical crashes on nov 5 (×3)
  match the known ~6h hard-freeze issue that `hosts/andromeda/configuration.nix` documents (crashDump enabled).
- SSH 30d: 186 Accepted — michael (99) + root (84) + nix-builder (2, remote builds working) all from
  `100.93.234.2` (meridian), plus 1 from `100.104.178.97` (hyperion-1, dec 17 — see CC-12). 28 Failed, all
  from meridian: pre-rotation `nix-builder` password/keyboard-interactive attempts (the user had no usable
  key before the dec 23 key rotation). No internet brute force (host is LAN/tailnet-only) (raw: `sshd-aggregates.txt`).
- nix-builder authorized key on andromeda = `SHA256:VN0wp…Aiyo` = **exactly the declared key** in
  `dendritic-modules/nix-builder-server.nix:14` — correctly deployed (contrast zenith, CC-16).
- All enabled system units in running closure; no hand-dropped user units (michael/root); no regular files in
  `/etc/systemd/system`; no ld.so.preload / profile.d; SUID only in container overlays + standard `/run/wrappers`;
  `/var/tmp`, `/dev/shm` clean. Recent /etc changes all cluster at the dec 25 00:50 activation (incl. k3s.yaml,
  iscsi send_targets for Longhorn pod CIDR 10.42.0.x — declared via k8s-longhorn module) (raw: `partA-persistence.txt`).
- Listeners/connections consistent with declared role: k3s (6443), Longhorn iSCSI to pod CIDR (10.42.0.18 ×30
  established), ncps, podman containers `mediaserver-newt` (fosrl/newt — declared `containers/newt.nix`) and
  `mediaserver-searxng` (port 4848 declared in `containers/searxng.nix`); peers are meridian/aether/zenith/
  Cloudflare (raw: `partC-network.txt`).
- `/tmp/kba/kube-bench` present — artifact of the parallel kube-bench audit subagent, not compromise.
- Running system `nixos-system-andromeda-27.05.20261216.dirty` — **dirty label** (same repo-ahead-of-running
  caveat as meridian, CC-10).
- sudo: no authentication failures in 30d.

### andromeda — not run

- `crontab -l` — cronie not installed (container-internal supercronic only). `chkrootkit`/`rkhunter` — CC-01.

## zenith

### CC-16 — nix-builder authorized key drift with live impact (medium)

- **Evidence**: declared builder key (`dendritic-modules/nix-builder-server.nix:14`) fingerprints to
  `SHA256:VN0wp1GEV2dUGnH1C2s/XfL5OZon+I4lqZoDkcaAiyo` — deployed correctly on **andromeda**, but zenith's
  `/etc/ssh/authorized_keys.d/nix-builder` holds a **different** key `SHA256:p75Dxy5BpWxnPd8MeMGgvYi/hXkJ1ZKRVbJOJXHPBfI`
  (raw: `raw/compromise-check/zenith/partA-persistence.txt`).
- Meridian (the build client) is configured with the **new** key: `/etc/nix/machines` →
  `ssh-ng://nix-builder@zenith … /root/.ssh/nix-builder-key`, and that key fingerprints to `VN0wp…`
  (verified on meridian; raw: `raw/compromise-check/meridian/zenith-build-failures.txt`).
- **Live impact**: zenith's sshd logged `PAM: Authentication failure for nix-builder from 100.93.234.2`
  repeatedly at 12:04–12:05 CET today, ending in `maximum authentication attempts exceeded` — key auth fails
  against the stale authorized key and, because `PasswordAuthentication yes`, ssh falls back to password
  attempts (raw: `raw/compromise-check/zenith/partB-logs.txt`, journal err 7d). 30d totals on zenith:
  12× `Failed password for nix-builder` + 6× `Failed none` from meridian (raw: `sshd-aggregates.txt`).
- zenith's running generation is `27.05.20261206.f13cc22` (deployed dec 14) — it predates the dec 23 key
  rotation documented in the repo's stage dirs (`02-implement/output.md`, `03-verify/output.md`).
- **Recommendation**: redeploy zenith from the current repo (deploy-rs) so `authorized_keys.d/nix-builder`
  matches the declared key; verify fingerprint `VN0wp…` afterwards; consider `PasswordAuthentication no`
  so key failures don't degrade into password attempts.

### CC-17 — Hand-dropped root authorized_keys on zenith (medium)

- **Evidence**: `/root/.ssh/authorized_keys` exists on zenith (regular file, **not** the NixOS-managed
  `/etc/ssh/authorized_keys.d/root`) containing key `SHA256:9tUPUovxSilhOTmyxdYu91dmLvCkBNZGj/GHDKPXDCM`
  with comment `nix-remote-builder meridian` (raw: `partA-persistence.txt`). sshd's `AuthorizedKeysFile`
  includes `%h/.ssh/authorized_keys`, so this file grants **root SSH login** to whoever holds the private half.
- Provenance: `03-verify/output.md` (committed at repo root) documents this fingerprint as meridian's *old
  manual* `/root/.ssh/nix-builder-key` pair, scheduled for replacement by the SOPS key — meridian has since
  been migrated (its key now fingerprints `VN0wp…`), but **zenith still trusts the old key for root**, and the
  old private key's current whereabouts/destruction is unverified. No private key material was found committed
  in the stage dirs (presence-checked only).
- **Recommendation**: remove `/root/.ssh/authorized_keys` from zenith (root keys belong in
  `/etc/ssh/authorized_keys.d/root`, declaratively); verify the old `9tUPUo…` private key is destroyed
  everywhere; rotate if any doubt. Treat as persistence-style undeclared root access until cleared.

### CC-19 — Stale root-owned repo snapshot in /var/tmp/nixos (info)

- **Evidence**: `/var/tmp/nixos/` on zenith is a root-owned copy of the fleet config (AGENTS.md, flake.nix,
  hosts/, dendritic-modules/, secrets/ with `thunderbird.sops.yaml`), dated 2026-11-24, `.git` present but
  with no remote/log (raw: `raw/compromise-check/zenith/vartmp-nixos-check.txt`, `zenith-loose-ends.txt`).
  No plaintext private keys found inside (presence check); secrets appear SOPS-encrypted.
- **Recommendation**: verify nothing unique/uncommitted lives there, then delete the snapshot; /var/tmp is
  volatile and outside config management.

### zenith — checks that came back clean

- All enabled system units in running closure (only `getty@.service` template artifact); no regular files in
  `/etc/systemd/system`; no hand-dropped user units for michael or root (all home-manager symlinks); no cron
  daemon; no ld.so.preload / profile.d; rc mtimes all 2026-12-14 18:35 = last activation; SUID only standard
  `/run/wrappers` (no container overlays — no docker/podman installed); `/tmp` clean (raw: `partA-persistence.txt`, `partC-network.txt`).
- SSH 30d: 283 Accepted — root (162, deploy-rs uses `sshUser = "root"` per `hosts/zenith/default.nix`) and
  michael (119) from meridian `100.93.234.2`, plus 2 from hyperion-1 `100.104.178.97` (dec 9/17 — CC-12).
  45 Failed, all from meridian (nix-builder pre-rotation attempts + 2 root password attempts). No sudo auth
  failures. Current boot dec 7 (kernel 7.3.6-zen1), clean shutdown entry (raw: `partB-logs.txt`, `sshd-aggregates.txt`).
- Listeners all plausibly declared: sshd :22, resolved :53/:5355, ncro 127.0.0.1:8642, tailscale0 listeners,
  `100.109.203.141:8080` (llama-cpp-router module), libvirt dnsmasq 192.168.122.1:53 (`virtualization.nix`)
  (raw: `zenith-loose-ends.txt`).
- authorized_keys.d: michael + root hold the single declared fleet key `SHA256:JJ6TOb…ALLo`; the nix-builder
  slot holds the stale key (CC-16). `passwd -S`: root `L`, michael `P`.
- Running system `27.05.20261206.f13cc22` — clean git ref (not dirty); generations 1709–1711 all same label.
- Established outbound IPv6 peers (Cloudflare + several Hetzner/other ranges) are **identical to aether's**
  peer set — consistent with shared VPN/tunnel relay infrastructure (tailscale DERP, netbird, pangolin);
  recommend the network-area agent map them (raw: `partC-network.txt`).

### zenith — not run

- `docker`/`podman ps -a` — neither installed on zenith. `crontab -l` — cronie not installed.
- `chkrootkit`/`rkhunter` — CC-01.

## Cross-host comparison

- **Hand-dropped user units**: found **only on meridian** (freenet.service, CC-02). aether, andromeda, zenith
  have zero regular files in `~/.config/systemd/user` — so this is host-specific, not fleet-wide config drift.
- **nix-builder key state** (key rotation of dec 23, documented in repo stage dirs `02-implement`/`03-verify`):
  meridian client key = new `VN0wp…` ✓; andromeda server key = new `VN0wp…` ✓; **zenith server key = stale
  `p75Dxy…` ✗ plus an extra hand-dropped root `authorized_keys` with the old `9tUPUo…` key ✗** (CC-16/CC-17).
  Pattern: zenith simply hasn't been redeployed since the rotation — drift, not compromise, but with live
  build-auth failures and an undeclared root access path.
- **SSH password auth**: aether hardened (`PasswordAuthentication no`, likely via the srvos server module);
  meridian, zenith, andromeda all `yes` (NixOS default) → fleet hardening gap (CC-07/CC-18). Only aether
  (public IP) receives internet brute force; LAN/tailnet hosts see only meridian-originated attempts.
- **PermitRootLogin**: andromeda `yes` (declared), all others `prohibit-password`. Root password is locked
  (`L`) on every host checked.
- **authorized_keys**: every host carries the same single declared fleet key (`SHA256:JJ6TOb…ALLo`) for both
  michael and root in `/etc/ssh/authorized_keys.d/` — consistent, declared; no unknown keys anywhere except
  zenith's extras (CC-16/17). No `authorized_keys` under `/home` on any host.
- **cron**: no host runs a system cron daemon (cronie/fcron absent everywhere); andromeda's only cron-like
  process is container-internal (ncps supercronic) — explained, benign.
- **ld.so.preload / /etc/profile.d**: absent on all four hosts. rc-file mtimes always cluster at the last
  activation timestamp (no manual edits).
- **SUID/SGID outside /nix/store**: only container-overlay image content (docker/podman/k3s) plus the standard
  `/run/wrappers` set on every host — no host-rootfs implants.
- **Generations**: meridian + andromeda run `.dirty`-labelled systems (built from a dirty jj working copy,
  repo changed after last build — CC-10); aether + zenith run clean git-ref labels. aether/zenith deploy via
  deploy-rs (`activatable-nixos-system`, single/few generations); meridian keeps 15 local generations.
- **Offline-host trust**: hyperion (100.84.135.4) logged into aether (sep 18); hyperion-1 (100.104.178.97)
  logged into andromeda (dec 17) and zenith (dec 9 + 17) — all as `michael` with the fleet key. Both hosts are
  now offline/unmanaged per scope.md (CC-12). Same unexpected state on multiple hosts = fleet hygiene issue
  (stale tailnet members), not compromise.
- **Brute-force exposure**: only aether sees internet-scale SSH brute force (18,988 failed/30d, CC-11);
  andromeda/zenith/meridian see none from outside the tailnet.

## Not run (final)

- `chkrootkit` / `rkhunter` on all hosts — removed from nixpkgs (unmaintained upstream); recorded as CC-01.
  Manual indicators (tmp executables, hidden /etc files, SUID, lsmod, preload) were run on all four hosts instead.
- `crontab -l` on all hosts — cronie not installed anywhere (no system cron daemon); andromeda's supercronic
  is container-internal (investigated, benign).
- `docker ps -a` on aether and zenith — docker not installed (aether uses podman, captured; zenith has neither).
- `netbird` CLI on meridian — not in PATH (service runs; CLI not shipped).
- `file` on meridian — not installed; used `od`/`grep -a`/`sha256sum` on binaries instead.
- Full raw sshd journal dumps — aggregated remotely (aether alone has 103,751 lines/30d); aggregates + samples
  saved under `reports/raw/compromise-check/<host>/`.
- homeassistant, voyager, hyperion, hyperion-1, callisto, david, pixel-10a, samsung-s21 — not scanned
  (unreachable/offline per scope.md).
- Memory forensics, disk imaging, EDR-style telemetry — out of scope for a read-only audit.
- Unresolved observation for the orchestrator: zenith logged repeated `PAM: Authentication failure for
  nix-builder from 100.93.234.2` at 12:04–12:05 CET today. Consistent with (a) meridian's distributed-build
  fallback caused by CC-16, or (b) another audit subagent probing SSH during the audit window. Client not
  definitively identified — please confirm no other agent was testing nix-builder logins at that time.
