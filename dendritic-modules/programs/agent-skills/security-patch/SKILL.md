---
name: security-patch
disable-model-invocation: true
description: >-
  Take a previous security-audit run (docs/security/<YYYY-MM-DD>/ with
  findings.json, triage.md, reports/) as starting context and work the open
  findings toward closure: fix planning (investigations / agent fix passes /
  human runbook / projects, dependency-ordered not severity-ordered), then
  execute one pass at a time — diffs per repo rules, human approval before
  EVERY apply, verification after each fix, findings.json statuses updated.
  Runs the triage walkthrough first if triage.md is missing. Manually invoked
  only: run /security-patch or ask the agent to patch an audit run.
metadata:
  display-name: Security Patch
---

# Security Patch

> **Manually invoked only** — this skill never auto-loads
> (`disable-model-invocation: true`). Run `/security-patch` or ask the agent to
> work an audit run's findings.

Takes a previous **security-audit** output directory as its starting context
and works the open findings toward closure, end to end: plan → execute →
verify → close. It is the fixing counterpart of the read-only audit skill;
the audit still never modifies anything, this skill never applies anything
without explicit human approval per pass.

**Safety stance:** this skill prepares everything (investigations, diffs,
dry-builds, verification commands, runbooks) and asks before every irreversible
step. One pass = one jj change, so every pass is reviewable and revertable.

## Input — starting context

`<audit-dir>` — a previous security-audit output directory containing
`findings.json` (default: the most recent `docs/security/*/` that has one;
confirm with the user if ambiguous). Read, in order:

1. `findings.json` — the machine-readable register (statuses, `status_note`,
   severity, area, source pointers). **Work only on `status: "open"`
   findings**; `accepted`/`closed` are untouched unless the user re-opens one.
2. `triage.md` — the human disposition record (phases, conditions,
   exceptions, dependencies). **If missing, run the Phase 0b triage
   walkthrough first** — this skill then works start-to-finish from a raw
   audit.
3. `audit.md` — the merged audit (remediation plan, cross-cutting themes).
4. `scope.md` + the area reports (`reports/<area>.md`) — evidence for the
   findings in scope; read `source_report` at `source_line` before touching a
   finding.

## Hard rules

1. **Human approval before EVERY apply, commit, switch, or cluster change.**
   Show the diff (and dry-build/plan output), wait for the human. No
   autonomous applying, ever. Read-only investigations and audit-dir
   bookkeeping (`fix-plan.md`, `findings.json` status updates) don't need
   per-step gates but their commits do.
2. **One pass = one jj change.** Never mix passes in one change, never amend
   unrelated working-copy work into a pass — if the working copy holds other
   work, create a dedicated change/workspace for the pass (repo rules:
   workspaces next to the main checkout, never inside it).
3. **Pre-flight conditions from `triage.md` are hard gates.** Execute and
   record them before the fix diff (e.g. SSH hardening only after verifying
   the user's key is authorized on EVERY host — no lockout).
4. **Verify every option/tool/setting name** against the appropriate authority
   before proposing it (NixOS MCP server, channel `unstable`, for NixOS
   options; provider docs for cloud/k8s). Recommendations marked "verify
   before applying" are deliberately unverified.
5. **Dry-run before apply**, per target platform: `jj st && nixos-rebuild
   dry-build --flake .#<host>` (NixOS), `terraform plan`, `kubectl diff`,
   config validators. The `jj st` snapshots the working copy so new files are
   visible to the flake.
6. **Never write secret values** into diffs, reports, or runbooks — cite
   path/name/`<redacted>`. Secret rotation is provider-side human work
   (runbook bucket), never agent-handled values.
7. **Stop conditions:** verification failure → stop, report, roll back if
   needed, do NOT start the next pass. Two failed attempts with one approach →
   diagnose and ask the human.
8. **Never delete findings.** `closed` requires date + note + verification
   evidence; `accepted` requires a reason. Re-open `accepted` only if the
   human asks.
9. **Rollback plan per pass** (e.g. `nixos-rebuild switch --rollback`,
   `jj abandon`, `kubectl rollout undo`) — state it in the pass plan before
   applying.
10. **The target repo's own rules apply** (formatting, indentation, secrets
    via SOPS, testing workflow, commit style).
11. Findings/bookkeeping updates (`findings.json`, `triage.md`,
    `fix-plan.md`) ride along in the pass's change, human-approved like
    everything else.

## Phase 0 — Intake

1. Locate and confirm the audit dir with the user (gate if ambiguous).
2. Read the starting-context files above. Build the working set: all
   `status: "open"` findings with their triage dispositions.
3. **If `triage.md` is missing → Phase 0b now.**
4. Confirm scope with the user (gate): which phases/findings to work now
   (default: all open, in plan order) — or a subset (e.g. "only phase 0").

## Phase 0b — Triage walkthrough (only when `triage.md` is missing)

Batch the open findings by area/theme (like the audit's area reports). For
each batch:

1. Present a compact table: ID, severity, title, proposed disposition
   (default proposal: critical/high → fix early phase; medium → fix later
   phase or investigate; low/info → accept/ongoing unless trivially fixable).
2. Ask the human to confirm or adjust per item (one `ask_user_question` per
   batch, `multiSelect` where sensible; per-item follow-ups for flagged
   items). Record conditions, exceptions, dependencies, and pre-flight
   requirements verbatim — they become hard gates in Phase 2.
3. Write `triage.md` into the audit dir in the format of the security-audit
   skill's `assets/triage-template.md` (sibling skill directory:
   `../security-audit/assets/triage-template.md`; if not found, use this
   minimum format: status summary table, dispositions by batch with
   conditions/dependencies, consolidated phasing, accepted/closed tables with
   reasons, flags & side observations).
4. Update `findings.json`: `status` + `status_note` per re-dispositioned
   finding, extend `schema.status`, add `summary.by_status`. Never delete or
   rename findings.

## Phase 1 — Fix planning

1. Split the working set into four buckets:
   - **Investigations** — findings whose fix depends on facts not yet known
     (inventory-then-lockdown, identify-then-decide, verify-then-delete).
     These produce facts, not diffs, and may block later passes.
   - **Agent fix passes** — coherent groups of diff-producing work (one
     area/theme per pass).
   - **Human runbook** — provider-side rotation, history purge + force-push
     coordination, maintenance-window work. Agent prepares the checklist;
     the human executes and confirms.
   - **Projects** — multi-step efforts that are not fixes (segmentation,
     migrations). Hand off to the repo's `docs/plans/` workflow; record the
     handoff in `findings.json` `status_note`.
2. Order by **dependency, not severity**: respect triage conditions
   (sops migration before rotation; inventory before lockdown; re-check after
   another fix). Investigations that block fixes go first.
3. Write `fix-plan.md` into the audit dir from
   `assets/fix-plan-template.md`: passes in order, each with findings, files
   to touch, pre-flight gates, verification commands, rollback, owner
   (agent/human), status; plus the runbook checklist and project handoffs.
4. **Gate:** human approves the plan (single question). Adjust per feedback
   and re-present.

## Phase 2 — Execute passes (one at a time, in plan order)

For each pass:

- **Investigation pass:** read-only checks only; record facts in the audit
  dir (`reports/raw/` or a notes file); update affected findings (some close,
  some become fixable, some stay blocked). If facts change the plan, re-plan
  and re-gate before continuing.
- **Agent fix pass:**
  1. Create the pass's dedicated jj change/workspace (rule 2).
  2. Execute pre-flight gates from triage (rule 3) and record evidence.
  3. Verify option names (rule 4); produce the diff per the target repo's
     rules; run the dry-run (rule 5).
  4. **Gate:** show diff + dry-run output; human approves.
  5. On approval, apply (with the human's go-ahead), then run the pass's
     verification commands (see `assets/verification-reference.md`).
  6. Verification fails → rule 7 (stop, report, roll back if needed).
  7. Update `findings.json` (closed + note + evidence, or open + blocker
     note) and `fix-plan.md` pass status; commit the pass's change with the
     bookkeeping (human-approved).
- **Human runbook item:** present the checklist step (what to rotate where,
  in what order, what to verify after); wait for the human's confirmation;
  record done + date in `fix-plan.md` and the finding's `status_note`.
- **Project:** create/update the `docs/plans/` entry per the repo's plans
  workflow (or record the handoff if plans are managed elsewhere); note it in
  `findings.json`.

Do not start the next pass until the current one is verified-and-closed or
explicitly deferred by the human.

## Phase 3 — Verify & close

- Targeted re-checks per finding type (`assets/verification-reference.md`),
  or re-run the relevant security-audit area agent for large passes.
- A finding is `closed` only with verification evidence (command + output
  path + date); otherwise it stays `open` with a blocker note.
- Update `summary` counts in `findings.json`; keep `audit.md`'s original
  counts intact (they describe the audit, not the patch progress).

## Phase 4 — Final report

Present: passes completed, findings closed with verification, findings still
open and why (blockers), runbook items pending human action, projects handed
off, and the proposed next passes. **Gate:** human approves the final state
(single question). The skill ends here; remaining work is a new
`/security-patch` run on the same audit dir.

## Harness notes (Mistral Vibe; adapt to other harnesses)

- Invocation: `disable-model-invocation: true`; user-invocable stays
  default-true so it stays in the slash menu.
- Gates: exactly one question via `ask_user_question`, `multiSelect: false`
  unless a batch disposition genuinely needs multi-select; the gate must be
  the **sole tool call** in its step; emit visible chat text before the gate.
- Subagents (optional): investigations and verification re-runs can be
  dispatched as clean-context subagents (`tools.agents.spawn`) reading this
  skill's rules + the audit dir's `scope.md`; the main agent keeps all
  apply-approval gates itself.
- Artifact-first: plans, diffs, verification outputs go to files in the audit
  dir; chat stays short with path links.
- If no subagent tool is available, run everything sequentially in-context
  and say so in the final report.
