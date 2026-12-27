# Run archive: 2026-12-remote-builders

Inventory-driven remote builders for the NixOS fleet. Moved builder
definitions into `inventory.builders` (data + schema + assertions) and
split the single `nix-builder` module into `remote-builders` (consumer)
and `nix-builder-server` (builder side).

**Final status:** shipped as commit `zonnxwzuxmll`. Meridian activated;
zenith blocked on disk space (no activation attempted per user direction);
andromeda evaluated but not activated.

## Stages

| Stage | Output | Status |
|---|---|---|
| `00-brainstorm/` | `concepts_brief.md` | approved |
| `01-plan/` | `output.md` | approved |
| `02-implement/` | `output.md` | approved |
| `03-verify/` | `output.md` | abandoned — zenith disk space, user stopped activation |

This run predates the ICM contract format and the `docs/` consolidation.
Its `CONTEXT.md` files are the original versions, kept as historical
record. The current template lives at `docs/_templates/task/`.
