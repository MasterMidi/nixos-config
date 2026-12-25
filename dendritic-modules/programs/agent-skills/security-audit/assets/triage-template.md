# Triage record — <audit name> <YYYY-MM-DD>

Interactive walkthrough of all <n> findings with the user, held on <date>.
This document is the authoritative disposition record; `findings.json` in this
directory carries the machine-readable statuses (`open` / `accepted` /
`closed`, with a `status_note` on every closed/accepted finding).

- **User decisions that override the audit** (record here, e.g. "repo remote
  stays public — exposure handled by rotation + history purge instead of
  making the remote private"). Where this record conflicts with `audit.md`'s
  original phasing, this record wins.
- **No fixes applied.** Fixing is the separate `security-patch` skill
  (`/security-patch`), which takes this audit dir as starting context; its
  hard gates include the pre-flight conditions recorded below. NixOS option
  names must be verified with the NixOS MCP server (channel `unstable`) at
  fix time; recommendations marked "verify option name" are deliberately
  unverified.
- **Session notes:** <anything about how the walkthrough ran, interruptions,
  recoveries — so the record is self-explanatory later>.

## Status summary

| Status | Count | Meaning |
|---|---|---|
| open | <n> | approved for fixing — see phasing below |
| accepted | <n> | risk accepted by user; reason in `status_note` |
| closed | <n> | not-a-finding / mitigated / informational / expected |

`findings.json` changes in this change: `status` + `status_note` on the
re-dispositioned findings, `schema.status` extended to document `accepted`
and `status_note`, and `summary.by_status` added. Findings already closed by
the audit itself are untouched. No findings were deleted or renamed.

## Dispositions by walkthrough batch

### Batch <n> — <area/theme>
- **<ID>** (<severity>): <open / accepted / closed> — <decision, fix phase,
  conditions, exceptions, dependencies, pre-flight requirements — verbatim,
  these become hard gates for security-patch>. 
- ...

## Remediation phasing (consolidated)

### Phase 0 — <name> (<when: start now / after pass X>)
- **<IDs>**: <action summary, dependencies>

### Phase 1 — <name>
- ...

### Maintenance window
- <IDs>: <work that needs a window>

### Ongoing hygiene
- <IDs>: <recurring tracks, compensating controls, CI follow-ups>

## Accepted findings (full reasons in `findings.json` `status_note`)

| ID | Severity | Reason (short) |
|---|---|---|
| <ID> | <sev> | <reason> |

## Closed findings

| ID | Severity | Reason (short) |
|---|---|---|
| <ID> | <sev> | <reason> |

## Flags & side observations (for review)
- <items the user should confirm or correct when reviewing this record>
- <side observations noticed during the walkthrough that are not findings>
