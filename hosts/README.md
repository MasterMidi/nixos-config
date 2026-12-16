# Hosts

One directory per machine; `default.nix` defines its
`flake.nixosConfigurations.<hostname>` by composing dendritic modules,
per-host files (`configuration.nix`, `system.nix`, ...) and user profiles.
Hosts opt into shared aspects via `self.nixosModules.<name>` and add
home-manager aspects to the user with `self.homeModules.<name>`.

- Pattern: keep host-specific settings in the host dir; anything shared
  becomes a dendritic module instead.
- Facts (IPs, roles, tags) come from `inventory/data/hosts.nix` — never
  hardcode them.
- Per-host SOPS secrets live in `hosts/<host>/secrets/`.

Read the root `AGENTS.md` first.
