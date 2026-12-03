# Workflow: Start Work in an Isolated Workspace

For parallel development — e.g. multiple agents working on different features simultaneously, or running long tests in one workspace while iterating in another. Each workspace has its own `@` so they don't step on each other.

## 1. Create the workspace

Start in the **main workspace**, not another task workspace. Pick a unique, simple workspace name. Create the new working copy as a sibling of the main repository, e.g. `/etc/nixos-my-feature` next to `/etc/nixos`. Verify that the name is unused (`jj workspace list`) and the destination doesn't already exist, including as a symlink. If the parent directory isn't writable, ask the user where to work; don't escalate privileges or create a nested workspace.

```bash
MAIN_REPO=$(jj workspace root)
WORKSPACE_NAME=my-feature
WORKSPACE_PATH="$(dirname -- "$MAIN_REPO")/$(basename -- "$MAIN_REPO")-$WORKSPACE_NAME"
BASE_REVISION=main
jj workspace list
if [ ! -e "$WORKSPACE_PATH" ] && [ ! -L "$WORKSPACE_PATH" ]; then
  jj workspace add "$WORKSPACE_PATH" --name "$WORKSPACE_NAME" -r "$BASE_REVISION" -m "feat: my feature"
else
  printf 'Workspace destination already exists: %s\n' "$WORKSPACE_PATH" >&2
fi
```

## 2. Enter the workspace

For OpenCode, move the session to the sibling directory if it will be the primary working directory; a shell `cd` alone doesn't move the session. The sibling doesn't inherit project configuration from the main checkout: choose a starting revision that contains the repository's `.opencode/` config and skill. If the required base doesn't have them, keep the session in the main checkout and target the sibling explicitly with tool paths and working directories.

Separate shell tool calls don't share variables or the working directory. Reuse the resolved absolute path and workspace name explicitly in later calls.

```bash
cd "$WORKSPACE_PATH"
jj workspace root
```

On jj versions that support `jj workspace add --colocate`, use it at creation time if the workspace needs Git-aware tools and isn't colocated by default. Otherwise, use `gh --repo OWNER/REPO` from the workspace. Don't point `GIT_DIR` at the main workspace's `.git` directory; that can expose its Git index to tools in the sibling.

## 3. Create a bookmark for the work

Create the bookmark *before* writing code, so it tracks the workspace's new change ID:

```bash
jj bookmark create "$WORKSPACE_NAME" -r @
```

Confirm to the user:

> Working on bookmark **<feature-name>** (change **<change-id>**) in workspace **<workspace-path>**. File edits auto-amend into this change. When done, run the commit/push/PR workflow to ship.

## 4. Work

Edit files freely. They are automatically amended into `@` whenever a jj command runs. Use the workflows in this skill (refine with `jj squash`/`jj absorb`/`jj describe`) the same way you would in the main workspace.

## 5. When done — clean up by explicit name

When cleanup is needed, use `jj workspace list` from the main checkout to verify the intended secondary workspace's name and path. If you cannot verify the target, don't guess or bypass the guard: explain why cleanup is needed and ask the user to handle it manually.

Use `jj workspace forget -- <workspace-name>` to unregister the verified workspace without deleting files. On jj versions that support it, `jj workspace remove -- <workspace-name>` unregisters the workspace **and deletes its files** in one step; use it only when deletion is requested and after checking for work and untracked files to keep. Never omit the name: `forget` with no name unregisters the **current** workspace, which can be the main one.

## Troubleshooting

- **`gh` says "not a git repository"** — pass `--repo OWNER/REPO` explicitly if the workspace isn't colocated.
- **"Working copy is stale"** — another workspace rewrote the working-copy commit. Run `jj workspace update-stale` in the affected workspace.
- **Cannot `cd` into the workspace** — verify `jj workspace list` shows it; if not, the `jj workspace add` failed.

## Multi-Agent Discipline

If multiple agents are sharing a repo:

- **One bookmark per agent.** Don't share bookmarks across agents.
- **One workspace per agent.** Filesystem isolation prevents agents from clobbering each other's working copies.
- **Branch from `main`, not from another agent's bookmark**, unless you really mean to build on top.
- **Push only your own bookmark.** Use `jj git push -b <my-bookmark>`, not `jj git push --all`.
