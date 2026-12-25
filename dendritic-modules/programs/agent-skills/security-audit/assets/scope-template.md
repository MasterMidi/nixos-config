# Security audit — scope & rules (<YYYY-MM-DD>)

Orchestrator: main agent on `<host>`. Output root: `<output-dir>`

- `reports/<area>.md` — area reports. **Write incrementally from the start.**
- `reports/raw/<area>/` — raw tool outputs (gitignored, local only; archived
  encrypted at the end of the audit when the repo uses sops).

## Targets

| Target | Type (repo / host / cluster / network) | Access (local / `ssh <host>` / network only) | Addresses / path | Role | Scanned |
|---|---|---|---|---|---|
| <target> | <type> | <access> | <IPs or repo path> | <role> | yes / partial / no (why) |

Offline / unreachable — record as **not scanned**: <list>.

## Selected areas

<list the areas selected at Phase 0 and what each runs on, per the SKILL.md
area table — e.g. "secrets, dependencies, code-scan on the repo;
compromise-check, hygiene on hosts a, b; k8s on cluster c; iac-scan on
infra/".>

## Authorization (granted by the user at the Phase 0 gate, <date>)

- **Read-only** on every target. Tools ephemeral where the platform supports
  it (`nix shell nixpkgs#<pkg>` on NixOS hosts; preinstalled tools elsewhere —
  install nothing). Nothing installed, no config changes, no reboots. Remote
  writes only in `/tmp`, cleaned up. Root (`sudo -n`) only where a tool
  requires it.
- **Active scanning depth authorized:** <host checks only / light active scans /
  full 65535 TCP port scans> — of <which targets>. TCP only unless UDP was
  explicitly authorized. No exploit scripts, no brute force, no DoS.
- `kubectl` read-only (`get`/`describe`/`auth can-i`/`config view`); secrets
  names/types only.
- Code areas review local source only; no live sites or third-party systems.

## Hard rules

Copy the twelve "Hard safety rules" from SKILL.md verbatim into this section
so every subagent needs only this one file. Additionally:

- Never write secret values/tokens/keys/passwords into any report or raw file.
- Artifact-first; incremental reports; `not run: <tool> — <reason>` for failures.
- Background processes for >4 min commands; stop all processes before finishing.
- No commits, no applies (`nixos-rebuild switch`, `terraform apply`,
  `kubectl apply`, ...), no repo modifications outside the output dir.
- Findings: ID `<area>-NN`, severity, scope, title, evidence (command + excerpt
  + raw path, or `path:line` for code findings), optional `cwe`, recommendation
  ("verify before applying" for option/tool names), status `open`; code-area
  findings carry a verification status per `assets/reference/verification.md`.
- Final message to the orchestrator: one short paragraph (paths, counts by
  severity, not-run list).

## Repo context (if a code repository is in scope)

- Repo path, VCS (jj colocated git / git / other), stack manifests detected,
  IaC dirs, k8s manifests, secrets handling (SOPS / env files / secret
  manager; never decrypt), CI configs, known oddities to verify.
