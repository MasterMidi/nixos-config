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
  or its `docs/decisions/` notes instead.
- Never write secrets, tokens, keys or private IPs into memory.

## Generated artifacts (EGM, ICM and similar skills)

Never write generated artifacts — EGM briefs, drafts, review and resolve
reports, ICM stage outputs, and similar skill outputs — into a project
root, in any project. All workflow artifacts live under one top-level
`docs/` folder. Unless a project's AGENTS.md defines its own layout, use
this default:

```
docs/
├── ideas/<YYYY-MM-DD>-<slug>/     # EGM: brief.md + draft.md
├── designs/<slug>/                # living design doc + review rounds
│   ├── design.md
│   └── round-NN/                  # stage reports + consolidated.md
│       └── goldfish_review_report.md
├── plans/                         # numbered infrastructure/operational plans
├── runs/<YYYY-MM-DD>-<slug>/      # ICM stage run archives (00-brainstorm/ … 03-verify/)
├── security/<YYYY-MM-DD>/         # security audit outputs
├── decisions/                     # ADRs / decision records
└── _templates/                    # factory: blank starters (ICM task template, …)
```

Each project opts into the sub-folders it needs; project AGENTS.md files
note only which workflow parts exist and any divergence from this layout,
never where things go. Cross-references use repo-relative paths; re-base
a skill-generated report's relative links when filing it.

If a project has no layout for these artifacts, ask where they go —
never fall back to the project root.
