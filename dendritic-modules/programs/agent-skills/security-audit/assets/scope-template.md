# Security audit — scope & rules (<YYYY-MM-DD>)

Orchestrator: main agent on `<host>`. Output root: `<output-dir>`

- `reports/<area>.md` — area reports. **Write incrementally from the start.**
- `reports/raw/<area>/` — raw tool outputs (gitignored, local only; archived
  sops-encrypted at the end of the audit).

## Targets

| Host | Access | Addresses | Role | Scanned |
|---|---|---|---|---|
| <host> | local / `ssh <host>` / network only | tailnet/LAN/public IPs | role | yes / partial / no (why) |

Offline / unreachable — record as **not scanned**: <list>.

## Authorization (granted by the user at the Phase 0 gate, <date>)

- **Read-only** on every target. Tools ephemeral via `nix shell nixpkgs#<pkg>`.
  Nothing installed, no config changes, no reboots. Remote writes only in
  `/tmp`, cleaned up. Root (`sudo -n`) only where a tool requires it.
- **Active scanning depth authorized:** <host checks only / light active scans /
  full 65535 TCP port scans> — of <which targets>. TCP only unless UDP was
  explicitly authorized. No exploit scripts, no brute force, no DoS.
- `kubectl` read-only (`get`/`describe`/`auth can-i`/`config view`); secrets
  names/types only.

## Hard rules

Copy the nine "Hard safety rules" from SKILL.md verbatim into this section so
every subagent needs only this one file. Additionally:

- Never write secret values/tokens/keys/passwords into any report or raw file.
- Artifact-first; incremental reports; `not run: <tool> — <reason>` for failures.
- Background processes for >4 min commands; stop all processes before finishing.
- No commits (jj), no `nixos-rebuild switch`, no repo modifications outside the
  output dir.
- Findings: ID `<area>-NN`, severity, scope, title, evidence (command + excerpt
  + raw path), recommendation ("verify option name before applying" for NixOS
  options), status `open`.
- Final message to the orchestrator: one short paragraph (paths, counts by
  severity, not-run list).

## Repo context (if a config repo is in scope)

- Repo path, VCS (jj colocated git / git), inventory location, k8s/infra dirs,
  secrets handling (SOPS; never decrypt), known oddities to verify.
