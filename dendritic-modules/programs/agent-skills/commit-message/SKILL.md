---
name: commit-message
description: "Load when writing or editing a jj change description (`jj describe`) or a git commit message (`git commit`). Enforces an imperative, WHY-focused subject plus a concise explanatory body, and normalizes/validates the final message with scripts/gen-commit-message.sh."
---

# Commit / change messages (jj + git)

Use this when writing a change description in jj (`jj describe -m ...`) or a
commit message in git (`git commit -m ...` / `-F file`).

## Workflow

1. Read the actual change first: `jj diff` or `git diff` (`git diff --cached`
   when staged). Never write a message from memory of the task.
2. Draft a subject and, if needed, a body using the rules below.
3. Generate the message with the script and pipe it straight into the VCS —
   no temp file needed (`scripts/...` = path relative to this skill dir):
   - jj: `scripts/gen-commit-message.sh 'feat(agent-skills)' 'add commit-message skill' 'Why this change...' | jj describe --stdin`
   - git: `scripts/gen-commit-message.sh 'fix' 'handle empty input' 'Why...' | git commit -F -`
   Args: `<prefix>` (`feat`, `feat(scope)`, or `-` for none), `<subject>`,
   then an optional description (extra args are joined into it). The script
   prints only the formatted message on stdout; diagnostics go to stderr, and
   on hard errors it emits nothing, so a bad message can never reach the pipe.
4. To validate/normalize an existing draft instead, pipe it through check
   mode: `printf '...' | scripts/gen-commit-message.sh | jj describe --stdin`.

## Subject rules (the WHAT, in one breath)

- One line, imperative mood: "add", "fix", "remove" — never "added",
  "fixes", "changed".
- Capitalize the first letter of a bare subject; after a `keyword(scope):`
  prefix keep the description lowercase (repo convention). No trailing
  period.
- 50 characters or less (hard error past 72).
- Optional conventional prefix `keyword(scope): ` — when used, `keyword` must
  be a key of the `ALLOWED_PREFIXES` dict at the top of
  `scripts/gen-commit-message.sh` (feat, fix, docs, style, refactor, perf, test,
  build, ci, chore, revert). Anything else (e.g. `duck(nix): ...`) is a hard
  error. Edit that dict to change what's allowed.
- Summarize the change; do not enumerate files or restate the diff.

## Body rules (the WHY — this is the important part)

- One blank line between subject and body.
- Explain **why** the change is needed: the problem, the constraint, or the
  decision behind it. Do NOT restate **what** changed (the diff shows that)
  or **how** (the code shows that).
- Very concise: only the most important details. Usually 1–3 short paragraphs
  or a few bullets, each line wrapped at 72 characters. If there is no deeper
  reason, say the one-line reason anyway (e.g. "aligns X with Y; no behavior
  change") instead of leaving the body empty or filler.
- Optional footers after another blank line: `Refs: #123`,
  `Co-authored-by: Name <email>`, `BREAKING CHANGE: ...`.

## The script

`scripts/gen-commit-message.sh '<prefix>' '<subject>' [description...]` (no args =
check mode, reads a draft from stdin) — safe to pipe into `jj describe
--stdin` or `git commit -F -`:

- Auto-normalizes: trailing whitespace, blank line after the subject, body
  paragraphs re-wrapped to 72 columns (paragraph breaks preserved), subject
  trailing period stripped, bare subjects capitalized.
- Hard errors (exit 1, nothing on stdout): empty message, subject over 72
  chars, prefix keyword not in the `ALLOWED_PREFIXES` dict.
- Warnings: subject over 50 chars, common non-imperative first word.
