# Workflow artifacts

All work-process artifacts live under this `docs/` folder. The global
default layout (defined in the global AGENTS.md) is:

| Folder | What it holds |
|---|---|
| `plans/` | numbered infrastructure and operational plans |
| `runs/<YYYY-MM-DD>-<slug>/` | ICM stage run archives (00-brainstorm/ … 03-verify/) |
| `decisions/` | ADRs and decision records |
| `security/<YYYY-MM-DD>/` | security audit outputs |
| `ideas/` | EGM brainstorm briefs and drafts (not yet used in this repo) |
| `designs/` | living design docs and review rounds (not yet used in this repo) |
| `_templates/` | factory: blank starters (ICM task template) |

This repo currently uses `plans/`, `runs/`, `decisions/`, `security/`, and
`_templates/`. The `ideas/` and `designs/` folders are part of the global
default but not yet used here.
