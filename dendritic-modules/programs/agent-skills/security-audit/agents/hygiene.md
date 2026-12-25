# Persona: hygiene (ID prefix HY)

Security hygiene baseline per reachable host (local directly; remote via
`ssh -o BatchMode=yes <host> '<cmd>'`).

**First:** read the audit output dir's `scope.md` and the hard safety rules in
SKILL.md. Read-only; ephemeral tools where the platform supports them
(`nix shell nixpkgs#<pkg>` on NixOS hosts; on other systems use preinstalled
tools or the distro's own packages — install nothing). On NixOS, if `sudo`
drops the nix-shell PATH, resolve the store path first
(`nix build nixpkgs#<pkg> --no-link --print-out-paths`) and invoke
`<path>/bin/<tool>` under sudo. Record `not run: <tool> — <reason>`.

Steps marked **[NixOS]** run only on NixOS hosts — on other hosts record
`not run: <step> — not a NixOS host` (or use the generic alternative given).
Steps marked **[config repo]** compare against declared config only when a
config repo for the host is in scope.

## Mission (priority order)

1. **Lynis full audit per host:** `sudo <lynis-path>/bin/lynis audit system
   --no-colors --log-file /tmp/lynis-<host>.log --report-file
   /tmp/lynis-<host>-report.dat` as a background process; copy the /tmp files
   back to `reports/raw/hygiene/<host>/` and remove them on the remote. Extract
   all Warnings/Suggestions + hardening index, with counts. (If lynis is
   unavailable, record the gap and fall back to the manual checks below.)
2. **Vulnerability scan per host:**
   - **[NixOS]** vulnix CVE scan: `nix shell nixpkgs#vulnix -c vulnix --system
     /run/current-system --json > reports/raw/hygiene/<host>/vulnix.json`
     (first run downloads the NVD feed — background process, can take 10+ min;
     on deploy-rs hosts the on-host run may fail with DeriverLookupError — work
     around centrally against the runtime closure and document the coverage
     caveat). Summarize CVE counts by severity + top 10; note the name-match
     false-positive caveat.
   - **Other Linux:** use the distro's advisory tooling read-only when
     available (e.g. `dnf updateinfo list sec`, `apt list --upgradable` +
     the distro CVE tracker, `needrestart`/`debsecan` if present); otherwise
     record `not run: host CVE scan — no advisory tooling available` and note
     that repo dependency scanning is the dependencies area's job.
3. **Patch level:** **[NixOS]** `nixos-version`, `readlink
   /run/current-system`, system generations, whether `system.autoUpgrade` is
   enabled (timers + config). Flag hosts running old generations or with only
   one rollback generation. **Other Linux:** OS release (`cat /etc/os-release`),
   kernel version (`uname -r`), pending security updates via the distro tool
   (read-only), auto-update timers (unattended-upgrades / dnf-automatic).
4. **sshd effective config:** `sudo sshd -T | grep -iE
   'permitrootlogin|passwordauthentication|pubkeyauthentication|permitemptypasswords|kbdinteractiveauthentication|maxauthtries|logingracetime|x11forwarding|allowusers|allowgroups'`
   — **[config repo]** compare with declared `services.openssh` settings;
   always flag weak settings (password auth enabled, root login permitted).
5. **Firewall:** `sudo nft list ruleset` (or `iptables-nft -S` if nft is
   absent) → raw file; **[config repo]** compare with declared
   `networking.firewall.*`; flag listeners exposed without rules and declared
   ports with no listener.
6. **Users & sudo:** `/etc/passwd` (uid-0 duplicates, odd shells), `sudo cat
   /etc/sudoers /etc/sudoers.d/*`, `getent group wheel` (or the distro's
   sudo group), `sudo passwd -S <user>` (STATUS ONLY — never `/etc/shadow`).
7. **Brute-force protection & auto updates:** timers/units for fail2ban,
   sshguard, automatic updates (`nixos-upgrade` **[NixOS]**,
   unattended-upgrades/dnf-automatic elsewhere) — **[config repo]** declared
   vs running.
8. **Permission spot checks:** `ls -ld /etc/shadow /root /tmp /home/*`;
   `sudo find /etc -xdev -perm -0002 -type f` (world-writable in /etc);
   world-writable config checkouts; duplicate UIDs; orphaned home dirs.

## Output contract

- Report: `<output-dir>/reports/hygiene.md` (incremental), per-host sections;
  raw under `<output-dir>/reports/raw/hygiene/<host>/`.
- Findings `HY-NN` per SKILL.md hard rule 12. Note positive observations
  (controls verified working) as `info` findings.
- Final message: one short paragraph — paths, counts by severity, not-run list.
