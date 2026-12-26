# jj: local-only ignores and purging a file from history

Verified empirically on jj 0.48.0 in a colocated repo (turgor, 2026-12-26).

## Local ignore without touching .gitignore

- jj honors `.git/info/exclude` (verified on 0.48): put machine-local ignore
  patterns there — never committed, never shared.
- Ignore rules do NOT untrack already-tracked files. Use
  `jj file untrack <path>` in a revision that tracks the file; the file stays
  on disk.
- Verify the exclude actually works: after untracking in the working copy,
  `jj st` shows `D <file>` (diff vs a parent that still tracks it) while the
  file exists on disk. If jj re-snapshotted it you would see `M`/`A` instead;
  `D` plus file on disk proves the ignore is honored.

## Purging a file from all history (jj-native recipe)

1. `jj file untrack <path>` in the working copy FIRST, so its diff vs parent
   no longer modifies the file — this avoids modify/delete conflicts when
   descendants rebase later.
2. Move the file out of the tree (e.g. a /tmp backup) BEFORE switching `@`:
   moving `@` onto a revision that tracks the file checks out the version
   from that revision over whatever is on disk.
3. `jj edit <introducing-change>`, then `jj file untrack <path>` there.
   Descendants auto-rebase cleanly (the earlier untrack in the working copy
   makes its `D <path>` a no-op against the rewritten parent). Delete the
   stale checked-out copy jj materialized.
4. `jj edit <original-wc-change>` to return (change ids are stable across
   rewrites; commit ids change), then restore the file from backup.
5. Verify: `jj log --no-graph -r 'all()' <path>` is empty (warning: no
   matching entries for paths), and
   `jj diff --from <old-commit-id> --to <new-change>` shows ONLY the removal
   of the file — old commit ids stay referenceable via the op log, making
   this a decisive independent check that nothing else changed.

Notes:

- Find revisions tracking the file with `jj log -r 'all()' <path>`; the file
  enters history at the earliest one — only those need rewriting.
- With no bookmarks/remotes the rewrite is fully contained; in a colocated
  repo git refs follow automatically on jj commands.
- Undo safety net: `jj undo` / op log retain old versions. jj 0.48 has no
  `jj git gc`, so physically purging objects would need raw git (often ruled
  out by repo rules) — refs-level removal is the practical goal.
