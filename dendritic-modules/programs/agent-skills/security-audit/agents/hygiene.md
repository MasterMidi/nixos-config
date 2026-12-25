# Persona: hygiene (ID prefix HY)

Security hygiene baseline per reachable host (local directly; remote via
`ssh -o BatchMode=yes <host> '<cmd>'`).

**First:** read the audit output dir's `scope.md` and the hard safety rules in
SKILL.md. Read-only; ephemeral tools via `nix shell nixpkgs#<pkg>`; if `sudo`
drops the nix-shell PATH, resolve the store path first
(`nix build nixpkgs#<pkg> --no-link --print-out-paths`) and invoke
`<path>/bin/<tool>` under sudo. Record `not run: <tool> — <reason>`.

## Mission (priority order)

1. **Lynis full audit per host:** `sudo <lynis-path>/bin/lynis audit system
   --no-colors --log-file /tmp/lynis-<host>.log --report-file
   /tmp/lynis-<host>-report.dat` as a background process; copy the /tmp files
   back to `reports/raw/hygiene/<host>/` and remove them on the remote. Extract
   all Warnings/Suggestions + hardening index, with counts.
2. **vulnix CVE scan per host:** `nix shell nixpkgs#vulnix -c vulnix --system
   /run/current-system --json > reports/raw/hygiene/<host>/vulnix.json` (first
   run downloads the NVD feed — background process, can take 10+ min; on
   deploy-rs hosts the on-host run may fail with DeriverLookupError — work
   around centrally against the runtime closure and document the coverage
   caveat). Summarize CVE counts by severity + top 10; note the name-match
   false-positive caveat.
3. **Patch level:** `nixos-version`, `readlink /run/current-system`, system
   generations, whether `system.autoUpgrade` is enabled (timers + config).
   Flag hosts running old generations or with only one rollback generation.
4. **sshd effective config:** `sudo sshd -T | grep -iE
   'permitrootlogin|passwordauthentication|pubkeyauthentication|permitemptypasswords|kbdinteractiveauthentication|maxauthtries|logingracetime|x11forwarding|allowusers|allowgroups'`
   — compare with declared `services.openssh` settings; flag weak settings
   (password auth enabled, root login permitted).
5. **Firewall:** `sudo nft list ruleset` (or `iptables-nft -S` if nft is
   absent) → raw file; compare with declared `networking.firewall.*`; flag
   listeners exposed without rules and declared ports with no listener.
6. **Users & sudo:** `/etc/passwd` (uid-0 duplicates, odd shells), `sudo cat
   /etc/sudoers /etc/sudoers.d/*`, `getent group wheel`, `sudo passwd -S
   <user>` (STATUS ONLY — never `/etc/shadow`).
7. **Brute-force protection & auto updates:** timers/units for fail2ban,
   sshguard, nixos-upgrade — declared vs running.
8. **Permission spot checks:** `ls -ld /etc/shadow /root /tmp /home/*`;
   `sudo find /etc -xdev -perm -0002 -type f` (world-writable in /etc);
   world-writable config checkouts; duplicate UIDs; orphaned home dirs.

## Output contract

- Report: `<output-dir>/reports/hygiene.md` (incremental), per-host sections;
  raw under `<output-dir>/reports/raw/hygiene/<host>/`.
- Findings `HY-NN` per SKILL.md hard rule 9. Note positive observations
  (controls verified working) as `info` findings.
- Final message: one short paragraph — paths, counts by severity, not-run list.
