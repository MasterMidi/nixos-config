# findings.json schema

`findings.json` is the machine-readable register of every finding in a
security-audit output directory. It is the input to a later fix pass (see the
"Fix-pass contract" in SKILL.md). Written by the main agent during Phase 2.

Top-level object:

| Field | Meaning |
|---|---|
| `audit` | `"security-audit"` |
| `date` | audit date, `YYYY-MM-DD` |
| `generated_by` | how the register was produced (main agent merge of N subagent reports) |
| `schema` | per-field documentation (self-describing) |
| `summary` | `{ total, by_severity: {...}, by_area: {...} }` — must match audit.md counts |
| `findings` | array of finding objects, sorted by severity then id |

Finding object:

| Field | Type | Meaning |
|---|---|---|
| `id` | string | stable ID, `<area>-NN` (CC/HY/NET/NC/K8/SC/CR/SM/IA/SE/DE) — never reuse across audits; reference it in fixes and status updates |
| `area` | string | subagent area that produced it: `compromise-check`, `hygiene`, `network`, `nixos-config`, `k8s`, `code-scan`, `code-review-changes`, `surface-map`, `iac-scan`, `secrets`, `dependencies` |
| `severity` | string | `critical` \| `high` \| `medium` \| `low` \| `info` |
| `scope` | string | affected target(s): host(s), `repo`, `cluster`, `fleet`, LAN, a folder, ... |
| `title` | string | short title |
| `status` | string | `open` \| `closed` \| `accepted` — fix passes work only on `open`; `accepted` needs a reason note; never delete findings |
| `source_report` | string | repo-relative path of the area report holding full evidence, e.g. `reports/hygiene.md` |
| `source_line` | int | line number in `source_report` where the finding starts |
| `body_excerpt` | string | first ~600 chars of the finding body (evidence summary) |
| `recommendation` | string \| null | concrete fix text when the subagent provided one; option/tool/setting names in it are **unverified** until checked against the appropriate authority (NixOS MCP for NixOS options, provider docs for cloud/IaC, ...) |
| `cwe` | string \| null | closest CWE entry (`CWE-<n>`) — code areas and IaC findings, from `assets/reference/sinks.md` / the check catalog |
| `verification` | string \| null | code areas only: `supported` \| `conditional` \| `needs_deployment_check` \| `rejected` (with reason), per `assets/reference/verification.md` |
| `causality` | string \| null | change reviews (`code-review-changes`) only: `introduced` \| `worsened` \| `pre_existing` |
| `check_id` | string \| null | IaC findings only: the catalog check ID (e.g. `AWS-NET-01`, `K8S-POD-02`) from `assets/reference/iac-checks.md` |

Conventions:

- Findings that appear in several areas (e.g. SSH password auth found by both
  `nixos-config` and `hygiene`) keep separate IDs; `audit.md` cross-references
  them in a "cross-cutting themes" section instead of duplicating rows.
- `info` findings include positive observations (controls verified working) —
  keep them; they document what not to break.
- When a fix lands, set `status: "closed"` and append a note with the date and
  the change that fixed it; re-run the relevant area to confirm.
