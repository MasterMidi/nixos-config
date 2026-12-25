# Fleet security audit — scope & rules (2026-12-25)

Orchestrator: main agent on `meridian`. Output root: `/etc/nixos/docs/security/2026-12-25/`

- `reports/<area>.md` — your area report. **Write it incrementally from the start** (create early, append as you go) so partial progress survives interruption.
- `reports/raw/<area>/` — raw tool outputs. Redirect large outputs here and grep/summarize; never paste large outputs into your context.

## Targets (SSH-verified reachable; all NixOS 27.05, user `michael`, key auth, passwordless `sudo -n`)

| Host | Access | Addresses | Role |
|---|---|---|---|
| meridian | local machine | tailnet `100.93.234.2`, LAN `192.168.1.5` (wlp1s0) | secondary workstation; also has docker0/br-* bridges and a `pangolin` tunnel interface (100.90.128.5/24) |
| aether | `ssh aether` | tailnet `100.98.127.33`, **public `138.199.154.23`** (IPv6 `2a01:4f8:c17:3c6f::1`) | Hetzner VPS, internet-facing: mail, netbird, headscale, pangolin, vaultwarden, tunnel, restic |
| andromeda | `ssh andromeda` | tailnet `100.109.225.26`, LAN `192.168.1.139` | home server: k3s server node (kubectl on meridian → `https://andromeda:6443`), media stack, ncps binary cache |
| zenith | `ssh zenith` | tailnet `100.109.203.141` | main workstation, remote Nix builder |
| homeassistant | network only (SSH port 22 refused) | tailnet `100.108.26.57` | HA appliance |

Offline / unreachable — record as **not scanned**: voyager (192.168.1.120, offline 360d), hyperion, hyperion-1, callisto (not on tailnet), david, pixel-10a, samsung-s21.

## Authorization (granted by the user on 2026-12-25)

- **Read-only** on every target. Tools run ephemerally via `nix shell nixpkgs#<pkg>` (verified working locally and over SSH on all hosts). Nothing installed, no config changes, no reboots, no service restarts.
- Remote hosts: write only to `/tmp` and delete afterwards; prefer capturing stdout locally instead.
- Use root (`sudo -n`) only where a tool requires it.
- **Active scanning authorized**: full TCP port scans (all 65535 ports, `-p-`) of the fleet hosts' tailnet IPs, an external full scan of aether's public IP `138.199.154.23` from meridian, and LAN discovery + full TCP port scans of discovered devices on `192.168.1.0/24` (meridian and andromeda are both on this LAN). TCP only — skip UDP and note it as a limitation. Use `-T4` with `--host-timeout`; no exploit scripts, no brute force, no denial-of-service.
- `kubectl` on meridian is **read-only** for this audit: `get`/`describe`/`auth can-i`/`config view` only. **Never print secret values** — `kubectl get secrets -o yaml` is forbidden; list names/types only.

## Hard rules

1. **Never write secret values, tokens, private keys or passwords into any report or raw file.** Reference by name/path/fingerprint only; redact anything secret-looking. Never `cat /etc/shadow`; `passwd -S` (status only) is fine.
2. **Artifact-first**: big outputs go to files under `reports/raw/<area>/`; summarize in context.
3. Report incrementally (see above).
4. If a tool fails or is unavailable, record `not run: <tool> — <reason>` in your report and continue. **Known gaps: `chkrootkit` and `rkhunter` are removed from nixpkgs** (unmaintained upstream) — do not attempt them; note the gap as a finding.
5. Verified package names in this nixpkgs pin: `lynis-3.1.7`, `nmap-7.993`, `vulnix-1.12.5`, `gitleaks-8.30.1`, `trivy-0.77.0`, `checkov-3.4.14`, `kube-bench-0.17.0`, `arp-scan-1.10.0`. If `sudo` drops the nix-shell PATH, resolve the store path first (`nix build nixpkgs#<pkg> --no-link --print-out-paths`) and invoke `<path>/bin/<tool>` under sudo.
6. Commands expected to take >4 minutes: run as a background process (`tools.process.start`) and poll with `tools.process.output`. Never leave processes running when you finish; stop the ones you started.
7. **Cross-check runtime state against the declared config** in `/etc/nixos` (`hosts/<host>/`, `dendritic-modules/`, `inventory/`) — on NixOS, undeclared running state is a compromise signal.
8. Findings format in your report — each finding: ID (`<area>-NN`), severity (critical/high/medium/low/info), scope (host or repo/cluster), title, evidence (command + short excerpt + raw file path), recommendation (concrete fix; reference config file/option where known, marked "verify option name before applying"), status `open`.
9. Do not commit anything (jj), do not run `nixos-rebuild switch`, do not modify any repo file outside `docs/security/2026-12-25/`.
10. Final message to the orchestrator: one short paragraph — report path, raw path, finding counts by severity, not-run list. No large dumps.

## Repo context

- `/etc/nixos` is a jj (colocated git) checkout of the NixOS flake config managing this fleet. `inventory/data/hosts.nix` = host metadata, `inventory/data/domains.nix` = FQDNs, `k8s/` = easykubenix cluster config, `infra/` = terranix/OpenTofu, `secrets/` = SOPS-encrypted secrets (encrypted; listing names is fine, never decrypt).
- Known repo oddities to verify and report if confirmed: stray committed stage dirs `00-brainstorm`…`03-verify` at the repo root; `flake.lock` present at root although AGENTS.md says inputs are pinned via `.tack/pins.toml` (check whether it is jj-tracked: `jj file list | grep flake.lock`).
