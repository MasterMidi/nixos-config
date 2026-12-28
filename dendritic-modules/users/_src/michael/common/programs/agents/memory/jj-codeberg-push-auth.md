# jj + Codeberg: fj OAuth token is invisible to git HTTPS pushes

- forgejo-cli (`fj`, nixpkgs attr `forgejo-cli`) keeps its OAuth token in `~/.local/share/forgejo-cli`; git — and therefore `jj git push` — does not see it, so HTTPS pushes fail with "Authentication failed for 'https://codeberg.org/...'".
- Fix: switch the remote to SSH with `jj git remote set-url origin git@codeberg.org:<user>/<repo>.git`. Verify the key first: `ssh -o BatchMode=yes -T git@codeberg.org` greets "Hi there, <user>!" when the key is registered on the Codeberg account.
- Create repos with `nix run nixpkgs#forgejo-cli -- repo create <name> -H codeberg.org -d "<desc>"` (public by default, `-P` = private). Avoid `-p/--push` when the local repo is jj: add the remote via `jj git remote add` and push via `jj git push --remote origin --bookmark main` (show `--dry-run` first).
- nixpkgs `fjo` (VoiDD/fjo, archived 2026-01-11) builds a binary that still identifies as `berg`; forgejo-cli is the actively maintained alternative.
- Sanity check: `jj log -r 'ancestors(main)'` counts jj's virtual root, so it reports one more commit than Codeberg shows for the same branch.
