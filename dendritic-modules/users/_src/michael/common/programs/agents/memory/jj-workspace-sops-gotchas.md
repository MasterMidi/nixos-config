# jj workspace & sops archive gotchas

Lessons from moving audit work into a dedicated jj workspace and committing
sops-encrypted archives (2026-12-25, nixos-config repo).

## jj

- Moving `@` to another change/workspace reverts the working-copy `.gitignore`
  to that change's version — previously-ignored untracked files then get
  re-snapshotted into the new `@`. Move untracked files out of the tree BEFORE
  switching `@`.
- `.gitignore` does not untrack already-tracked files in jj — use
  `jj file untrack <path>` (run where the files are tracked).
- jj refuses to snapshot files over `snapshot.max-new-file-size` (default
  1 MiB) with only a warning — large committed archives need
  `jj config set --repo snapshot.max-new-file-size 4194304` (repo-local config,
  not versioned; flag it to the user).
- Creating a workspace next to a root-owned parent (e.g. `/etc`) needs
  `sudo mkdir` + `sudo chown user:group` first; match the ownership of the
  existing checkouts.
- nix flakes in a jj workspace still require git-tracked files: run
  `git add -A` (repo rule) from the workspace before `nixos-rebuild dry-build`;
  nix's error message suggests `git add -N <path>` for new directories.
- Describing a parent change rebases its descendants ("Rebased N descendant
  commits") — normal jj behavior; verify with `jj log` afterwards.
- External git mutations (`git add -A` for flake visibility) mark jj working
  copies **stale**; `jj workspace update-stale` then resets the working copy
  and discards files that were never snapshotted. Snapshot/verify uncommitted
  work first; recovery is possible via the divergent change's other commits
  (`jj log -r 'change_id(<id>)'`, then `jj edit <commit>` and abandon the
  empty duplicate).
- Squashing a change into a revision that predates a file the change edits
  (e.g. a notes file added by an intermediate change) conflicts — resolve by
  keeping the file in the change that added it (`jj restore <path>` in the
  conflicted revision removes it there) and applying the edit in the owning
  change instead. Empty working-copy changes are auto-abandoned when you
  `jj edit` elsewhere.

## sops binary archives

- `creation_rules` must match the archive filename — a catch-all matching only
  `yml|yaml|json|env|ini|conf` does NOT cover `*.tar.gz.sops`; add an explicit
  `path_regex` rule (admin-only key group for sensitive archives).
- Encrypt binary with
  `sops encrypt --input-type binary --output-type binary --filename-override <repo-relative-path> <file> > out.sops`
  (the override makes creation-rule matching use the final path); encrypted
  size is roughly 4/3 × plaintext (base64 envelope) — budget against the jj
  snapshot limit.
- Verify round-trips without writing plaintext:
  `sops decrypt --input-type binary --output-type binary out.sops | tar -tz | wc -l`
  vs the tarball's entry count; an idempotent decrypt helper script
  (`--force` to overwrite) restores plaintext into a gitignored path for local
  or agent use.
