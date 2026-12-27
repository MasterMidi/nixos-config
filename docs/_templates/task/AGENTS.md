# Task workspace: <task-name>

<One sentence: what this task is and what leaves it.>

Repo root: <path to the main checkout, e.g. `../../nixos` when this
workspace is a sibling of `/etc/nixos`>. Adjust all `Repo root` references
in the stage contracts below to match.

## Where things live

| Folder | What it holds |
|---|---|
| `00-brainstorm/` | concept brief (EGM brainstorm) |
| `01-plan/` | implementation plan |
| `02-implement/` | applied changes + dry-build results |
| `03-verify/` | verification review + activation notes |

## Route by what just happened

| If | Go to | Then stop at |
|---|---|---|
| starting a new task | [00-brainstorm](00-brainstorm/CONTEXT.md) | human approves `concepts_brief.md` |
| brainstorm approved | [01-plan](01-plan/CONTEXT.md) | human approves `output.md` |
| plan approved | [02-implement](02-implement/CONTEXT.md) | human reviews the diff |
| diff reviewed | [03-verify](03-verify/CONTEXT.md) | human decides on deployment |
| asked for status | scan `*/output.md` status headers | report what exists |

## The one rule

Nothing moves to the next stage until the current stage's check passes.
Status is the first line of each `output.md` (after the title):
`Status: <draft|approved|blocked|abandoned> — <reason>`.
