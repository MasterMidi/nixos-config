# Verification reference — targeted re-checks per finding type

Use these after a fix pass to verify a finding is actually closed. A finding
is `closed` only with evidence: command + output saved under the audit dir
(`reports/raw/patch-<pass>/` or similar) + date. If the re-check still shows
the issue, the finding stays `open` with a blocker note — do not force it
closed. For large passes, re-running the relevant security-audit area agent
is also valid verification.

| Finding type | Re-check command(s) | Expected result |
|---|---|---|
| SSH hardening (password auth, root login) | `sudo sshd -T \| grep -iE 'passwordauthentication\|permitrootlogin'` per host | `passwordauthentication no`, `permitrootlogin prohibit-password` (or as fixed) |
| SSH key authorization (pre-flight) | `ssh -o BatchMode=yes -o ConnectTimeout=5 <host> hostname` from the user's machine, incl. root where deploy-rs needs it | login succeeds on EVERY host before any sshd change |
| Secrets in repo (working tree) | `gitleaks dir <repo> --redact` (or the secrets area's patterns) | no hits for the fixed files |
| Secrets in history | `gitleaks detect --source <repo> --log-opts=--all --redact` after the purge | no hits for purged commits (note: purge rewrites history — coordinate) |
| SOPS migration | `sops filestatus <file>` per migrated file; grep for plaintext literals | all secret files encrypted; no literal remains |
| Firewall / stale ports | `sudo nft list ruleset` (or `iptables-nft -S`); `sudo ss -tulpn` | closed ports absent from ruleset; no listener on closed ports |
| Service bind addresses | `sudo ss -tulpn \| grep <port>` per host | admin surfaces bound to 127.0.0.1 (or the dedicated interface) |
| k8s RBAC | `kubectl auth can-i --list --as=<sa>`; `kubectl get clusterrolebindings -o wide` | self-escalation paths gone; no wildcard bindings to the SA |
| k8s pod security | `kubectl get pods -A -o json \| jq <privileged/hostPath/runAsRoot checks>` | no privileged containers / hostPath / root where fixed |
| k8s secrets encryption at rest | `kubectl get secrets -A --raw /healthz` style check per cluster docs; k3s config `secrets-encryption: true` | encryption enabled; old secrets rotated |
| k8s cleanup (namespaces, helm release secrets) | `kubectl get ns`; `kubectl get secrets -A \| grep <pattern>` | undeclared namespace/secrets gone |
| systemd units / drift | `systemctl list-unit-files --state=enabled`; cross-check declared config | removed units gone; no undeclared enabled units |
| File permissions | `ls -ld <path>`; `sudo find /etc -xdev -perm -0002 -type f` | modes as fixed; no world-writable files |
| Users / UIDs | `getent passwd \| awk -F: '{print $3}' \| sort \| uniq -d` | no duplicate UIDs; orphaned homes handled |
| autoUpgrade / patch level | `systemctl list-timers \| grep -i upgrade`; `nixos-version` per host | upgrade timer present; hosts on current generation |
| LLMNR / resolved | `resolvectl status \| grep -i llmnr` per host | `LLMNR=no` |
| fail2ban | `sudo fail2ban-client status <jail>` per host | jail active with the intended filters |
| Inventory extension | re-run the inventory assertions (`inventory/` eval) | new devices pass schema + assertions |
| Exposed admin surface via reverse proxy | `curl -sI https://<fqdn>` + direct-port check from an external vantage | port no longer reachable directly; proxy requires auth |

General rules: save every re-check output to a file under the audit dir;
cite the file path in the finding's `status_note`; never paste secret values
into verification output (redact); if a re-check needs a vantage point you
don't have (external scan), record it as an open question for the human
instead of guessing.
