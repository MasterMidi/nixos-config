# devenv + direnv + Zed editor setup

## devenv direnv integration (.envrc)
- direnv does NOT provide `use devenv` built-in; `use_devenv` is defined by `devenv direnvrc`.
- Correct .envrc for devenv v1.4+ (verified with devenv 2.4.0 / direnv 2.38.2):

  #!/usr/bin/env bash
  eval "$(devenv direnvrc)"

  use devenv

- A one-line `use devenv` .envrc fails with "use_devenv: command not found".
- After editing .envrc, `direnv allow` must be re-run (content hash changed).
- Verify without touching the interactive shell: `direnv exec <project-dir> bash -c 'which cargo'` (no `--` separator; `direnv exec <dir> <cmd>`).
- devenv 2.0+ also has native auto-activation (`devenv hook`) that needs no direnv, but direnv remains fine for in-place env modification.
- Remember to gitignore .direnv/ (devenv init does this by default).

## Zed editor direnv support
- Zed has built-in direnv integration: setting `load_direnv` (default `"direct"` = runs `direnv export json`; alternatives `"shell_hook"`, `"disabled"`). No extension needed.
- With an allowed .envrc, Zed picks up the project environment for tasks, terminals, and language-server PATH lookup — this fixes "No such file or directory (os error 2)" when spawning toolchain binaries (e.g. cargo) from debug build steps.
- Zed must be fully restarted after .envrc changes to re-read the project environment.
- Known rough edges (open issues): debugger sessions and integrated terminal do not always inherit the direnv environment; if debugging still fails, use an explicit .zed/debug.json whose build step wraps the command in `devenv shell`.
- Rust debugging in Zed: built-in via CodeLLDB adapter; lib-only crates are debugged through their #[test]s (F4 / gutter), no main.rs needed.
