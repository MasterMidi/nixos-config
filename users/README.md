# Users

Home-manager configuration per user: `users/<name>/common/` applies on every
host, and profile dirs on top of it (`michael/graphical`, `michael/server`,
`michael/<hostname>`) narrow it per machine. Root gets the same treatment via
`users/root/`.

- Pattern: cross-host user config goes in `common/`; shared home-manager
  aspects used across users are dendritic `homeModules.<name>`, imported by
  the host's `default.nix`.
- Michael's shared home-manager programs live in
  `users/michael/common/programs/` (including the global agent instructions
  in `programs/agents/`).
- User secrets are SOPS files under the profile's `secrets/`.

Read the root `AGENTS.md` first.
