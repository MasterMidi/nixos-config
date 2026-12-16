# Users

Home-manager configuration lives here as dendritic aspects: each
`users-*.nix` file sets `flake.nixosModules.users-<name>` pointing at a
profile under `_src/` (`_src/michael/common/`, `_src/michael/graphical`,
`_src/michael/server`, `_src/michael/<hostname>`, `_src/root/`), which hosts
import by name (`self.nixosModules.users-michael-common`) instead of by path.

- Pattern: cross-host user config goes in `_src/<user>/common/`; shared
  home-manager aspects used across users are dendritic `homeModules.<name>`
  aspects elsewhere under `dendritic-modules/`.
- Michael's shared home-manager programs live in
  `_src/michael/common/programs/` (including the global agent instructions
  in `programs/agents/`).
- User secrets are SOPS files under the profile's `secrets/`.

Read the root `AGENTS.md` first.
