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
| `id` | string | stable ID, `<area>-NN` (CC/HY/NET/NC/K8) — never reuse across audits; reference it in fixes and status updates |
| `area` | string | subagent area that produced it: `compromise-check`, `hygiene`, `network`, `nixos-config`, `k8s` |
| `severity` | string | `critical` \| `high` \| `medium` \| `low` \| `info` |
| `scope` | string | affected host(s), `repo`, `cluster`, `fleet`, LAN, … |
| `title` | string | short title |
| `status` | string | `open` \| `closed` \| `accepted` — fix passes work only on `open`; `accepted` needs a reason note; never delete findings |
| `source_report` | string | repo-relative path of the area report holding full evidence, e.g. `reports/hygiene.md` |
| `source_line` | int | line number in `source_report` where the finding starts |
| `body_excerpt` | string | first ~600 chars of the finding body (evidence summary) |
| `recommendation` | string \| null | concrete fix text when the subagent provided one; NixOS option names in it are **unverified** until checked with the NixOS MCP server (channel `unstable`) |

Conventions:

- Findings that appear in several areas (e.g. SSH password auth found by both
  `nixos-config` and `hygiene`) keep separate IDs; `audit.md` cross-references
  them in a "cross-cutting themes" section instead of duplicating rows.
- `info` findings include positive observations (controls verified working) —
  keep them; they document what not to break.
- When a fix lands, set `status: "closed"` and append a note with the date and
  the change that fixed it; re-run the relevant area to confirm.
