# Memory update workflow (executor reference)

You are the subagent executing an agent-memory update for the nixos-config
repo. The calling agent handed you: the topic (kebab-case slug), the full note
text (Markdown), the MEMORY.md index line, and this file's path. This file is
the authoritative how-to — follow it exactly.

Memory lives in the nixos-config repo at
`dendritic-modules/users/_src/michael/common/programs/agents/memory/` (one
Markdown file per topic plus the `MEMORY.md` index), deployed to
`~/.config/agents/memory/` by home-manager. The memory repo's default checkout
is `/etc/nixos`; run the jj commands from there unless a step says otherwise.

## Hard rules

1. **Never write through `~/.config/agents/memory`.** It is a home-manager
   symlink chain resolving into the *default checkout's working tree*
   (`/etc/nixos/...`). Writing there dirties whatever pending change is
   checked out — this has destroyed pending work before. Always edit at the
   workspace path.
2. **Never write secrets, tokens, keys, or private IPs** into the note or the
   index line. If the handed-over content contains any, stop and report back
   instead of writing it.
3. jj only, never raw git. The nixos-config repo rules apply (show a diff and
   wait for approval before committing/integrating when required).

## Workflow

1. **Base** — from `/etc/nixos`, create a throwaway workspace off the current
   mainline tip:
   `jj workspace add /tmp/nixos-memory --name nixos-memory -r '@-'`
   - Base on the default workspace's parent (`@-`), NOT the `main` bookmark:
     the bookmark can be stale (verified 2026-12-25: bookmark at Dec 20 while
     the real tip was Dec 25). Basing on a stale bookmark forces a large,
     conflict-prone rebase of pending work at integration time.
   - If the workspace already exists, verify with `jj workspace list`, then
     `jj workspace forget nixos-memory` and `rm -rf /tmp/nixos-memory` first.
2. **Write** in `/tmp/nixos-memory` (at the workspace path, never via the
   symlink):
   - Read the existing `.../memory/MEMORY.md` first to match the index format
     and avoid duplicate topics.
   - Note file:
     `dendritic-modules/users/_src/michael/common/programs/agents/memory/<slug>.md`
     containing the handed-over note text.
   - Index: append the handed-over line to `.../memory/MEMORY.md`.
3. **Describe** with the fixed format (subject only):
   `docs(memory): <topic>`
   If the commit-message skill is available, generate via its script:
   `gen-commit-message.sh 'docs(memory)' '<topic>' | jj describe --stdin`
4. **Integrate** into the default workspace (from `/etc/nixos`):
   `jj rebase -r @ -d <memory-change>`
   This slots the memory commit between the mainline tip and the default
   working copy, carrying pending work along on top. If pending work touches
   the same files (e.g. two appends to MEMORY.md), expect a conflict: resolve
   keeping both lines (pending work's lines first, then the memory lines),
   then confirm `jj st` shows no conflict.
5. **Clean up**: `jj workspace forget nixos-memory` (pass the name explicitly;
   verify with `jj workspace list`) and `rm -rf /tmp/nixos-memory`.
6. **Verify**: in the default checkout, `jj st` shows only its own pending
   work with the memory commit as parent, and the note is live at
   `~/.config/agents/memory/<slug>.md` via the symlink.

## Gotchas

- A note only becomes visible via `~/.config/agents/memory/` after integration
  into the default checkout — the symlink points at its working tree.
- Never `jj abandon` a working copy that may hold unsaved memory work.
  Abandoned working-copy changes are hidden but recoverable by commit id via
  `jj op log`; this workflow exists so memory always lands as its own commit
  instead of pending work.
- Integration conflicts are expected when the default `@` has pending appends
  to MEMORY.md; keep both sides' lines when resolving.

## Report back

Return to the calling agent: the memory commit id and its description, the
default checkout's final `jj st` output, any conflicts encountered and how they
were resolved, and confirmation that the note is live via the symlink.
