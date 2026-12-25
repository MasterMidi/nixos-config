# 2026-12-25 — security-audit skill & audit artifact policy

## Context

The first fleet security audit (`docs/security/2026-12-25/`, 101 findings)
found that the repo remote is public (`github.com/MasterMidi/nixos` →
`nixos-config`, HTTP 200 unauthenticated) while containing plaintext secrets —
see the audit's critical findings NC-01/02/05/06/10/12. Raw audit output
(rulesets, `sshd -T`, journal excerpts, key fingerprints, scan data) reveals
internal topology and must not sit on a public remote. The reports themselves
add little marginal exposure: the repo already maps the infrastructure
(`inventory/`, `hosts/`), and findings lose value once fixed.

## Decision

- New global skill `security-audit`
  (`dendritic-modules/programs/agent-skills/security-audit/`), wired via
  `agents.skills` in `agent-skills.nix`. Phased orchestration: scope gate →
  clean-context subagents (compromise-check, hygiene, network, conditional
  nixos-config and k8s) → merge into `audit.md` + `findings.json` → artifact
  policy → human review gate. Default output `docs/security/<YYYY-MM-DD>/`.
- Artifact policy: plaintext `reports/raw/` is gitignored
  (`docs/security/*/reports/raw/`) and `jj file untrack`ed; the sops-encrypted
  `raw.tar.gz.sops` is committed instead (admin-only creation rule in
  `.sops.yaml`); `reports/*.md`, `audit.md`, `findings.json`, `scope.md` stay
  tracked. `scripts/decrypt-raw.sh` restores plaintext locally (idempotent);
  `scripts/archive-raw.sh` packs + encrypts + verifies. The skill is manually
  invoked only (`disable-model-invocation: true` frontmatter, verified against
  the Vibe 3.2.2 source).
- The skill never applies fixes. Findings are consumed by a separate,
  human-approved fix pass using `findings.json` (statuses
  open/closed/accepted).

## Consequences

- jj repo-local `snapshot.max-new-file-size` raised to 4 MiB (encrypted
  archives exceed the 1 MiB default; local config, not versioned).
- The first audit and the skill live in the jj workspace
  `../nixos-security-audit` (changes `ls` and `ul`), stacked on the
  pre-existing undescribed builders change `zo`; main checkout untouched.
  Activation happens on the next home-manager/nixos switch — switching from
  the workspace would also activate `zo`.
- The live memory symlink (`~/.config/agents/memory`) points at the main
  checkout, so memory notes written from a workspace land in the workspace
  tree until the stack is merged.
- Open follow-ups from the audit (phase 0 of its remediation plan): rotate the
  exposed secrets (NC-01/02/03/05/10/11/12) and make the repo private.
