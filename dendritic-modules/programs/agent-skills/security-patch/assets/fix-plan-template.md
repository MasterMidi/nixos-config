# Fix plan — <audit dir name> (<YYYY-MM-DD>)

Source: `<audit-dir>` (findings.json + triage.md + audit.md). Plan date:
<date>. Planner: main agent with the human. Status: DRAFT / APPROVED /
IN PROGRESS / DONE.

Working set: <n> open findings from `findings.json` (accepted/closed
untouched). Bucket split: <n> investigations, <n> agent fix passes, <n>
human runbook items, <n> projects.

Ordering rule: **dependency, not severity** — triage conditions and
blocking investigations first.

## Passes (in execution order)

| # | Pass | Findings | Owner | Pre-flight gates | Verification | Rollback | Status |
|---|------|----------|-------|------------------|--------------|----------|--------|
| 1 | <name> | <IDs> | agent / human / investigation | <gates from triage> | <commands> | <rollback> | pending |

## Pass detail — <pass #>: <name>

- **Findings:** <IDs with one-line titles>
- **Owner:** agent fix pass / investigation / human runbook / project
- **Files to touch:** <paths>
- **Pre-flight gates (hard, from triage.md):** <e.g. verify SSH key
  authorized on every host before disabling password auth>
- **Option-name verification:** <NixOS MCP unstable / provider docs — list
  the names to verify>
- **Dry-run:** <jj st && nixos-rebuild dry-build --flake .#<host> / terraform
  plan / kubectl diff>
- **Apply:** <command, only after human approval>
- **Verification:** <targeted re-check commands + expected result>
- **Rollback:** <command>
- **Dependencies:** <passes that must complete first / findings that block>
- **Status:** pending / in progress / verified-closed / blocked (<reason>) /
  deferred (human)

## Human runbook checklist

Provider-side and coordinated actions the agent cannot perform. The agent
presents each step; the human executes and confirms.

| # | Step | Findings | Detail (what, where, order) | Verify after | Done (date) |
|---|------|----------|------------------------------|--------------|-------------|
| 1 | <e.g. rotate PocketID/OIDC secret> | <IDs> | <provider console → update sops> | <re-scan / login test> | — |

## Project handoffs

| Finding(s) | Project | Handoff (docs/plans/ entry or owner) | Status |
|---|---|---|---|
| <IDs> | <e.g. guest-VLAN segmentation> | <docs/plans/ path or "to be planned"> | pending |

## Progress log

- <date> — pass <#> <name>: <outcome, verification evidence path, findings
  closed/remaining>
