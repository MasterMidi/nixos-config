# Global Agent Instructions — Michael Graversen

Applies to every project on every machine. Deployed from my nixos-config repo
via home-manager: edit it there, never in place. A project's AGENTS.md
overrides this file when they conflict.

## Version control

- Always use Jujutsu (jj), never raw git commands. If something needs git,
  go through `jj git ...`.
- Show a diff and wait for approval before committing or applying changes.

## Working style

- Work in stages and stop for review between stages. Never chain
  plan, implementation and verification without a human checkpoint.
- Read the project's AGENTS.md and its routing table before touching files.
  Load only the context the current task needs.
- When scope is ambiguous, ask. Do not guess and build the wrong thing.

## Memory

- Before non-trivial work, check ~/.config/agents/memory/MEMORY.md for
  relevant notes.
- After the work ships, write durable, cross-project lessons back: one
  file per topic in ~/.config/agents/memory/ plus one line in the index.
  Lessons that only apply to one project go in that project's AGENTS.md
  or its decisions/ notes instead.
- Never write secrets, tokens, keys or private IPs into memory.

## Generated artifacts (EGM and similar skills)

Never write generated artifacts — EGM briefs, drafts, review and resolve
reports, and similar skill outputs — into a project root, in any project.
Unless a project's AGENTS.md defines its own layout, use this default:

- Brainstorm session → `docs/ideas/<YYYY-MM-DD>-<slug>/` holding
  `brief.md` (egm-brainstorm) and `draft.md` (egm-draft)
- Living design doc → `docs/designs/<slug>.md`
- Review pass → `docs/designs/<slug>/round-NN/` (stage reports +
  `consolidated.md`); the resolve pass working through that round files
  its `goldfish_review_report.md` in the same `round-NN/` directory
- Cross-references use repo-relative paths; re-base a skill-generated
  report's relative links when filing it

If a project has no layout for these artifacts, ask where they go —
never fall back to the project root.
