# AI Agent Instructions for NixOS Configuration Repository

Production NixOS flake config managing multiple machines. This is the primary
agent reference; README.md has the human overview.

## Critical Rules (Never Break These)

1. **Formatting**: `pkgs.nixfmt` only (`nixfmt-rfc-style` is an alias for it).
2. **Indentation**: tabs (size 2) per `.editorconfig`.
3. **Testing**: always `git add -A && nixos-rebuild dry-build --flake .#<hostname>`
   before applying changes. `git add` is required — flakes only see git-tracked
   files; untracked files are silently ignored.
4. **Secrets**: never commit plaintext secrets — SOPS with age encryption only.
5. **Verify with the NixOS MCP server** (channel `"unstable"`) before using any
   package name or NixOS/Home Manager option. Never guess names; on a rename/alias
   warning, look up the correct name via MCP. Prefer Home Manager modules over raw
   `home.packages`.
6. **Consistency**: follow existing codebase patterns; update this file and
   README.md when making structural changes.

## Repository Layout

```
/etc/nixos/
├── flake.nix          # flake entry, defines all hosts
├── hosts/<hostname>/  # per-host configs (meridian, zenith, andromeda, aether, hyperion, voyager, pyxis, callisto)
├── dendritic-modules/ # shared nixos + home-manager modules
├── modules/nixos/      # custom NixOS modules
├── pkgs/              # custom packages
├── profiles/          # reusable profile modules
├── users/             # home-manager configs
├── secrets/           # shared SOPS secrets; hosts/<h>/secrets/ per host
├── infra/             # terranix/OpenTofu
├── k8s/               # kubernetes manifests
└── .tack/pins.toml    # flake input pins (see below)
```

Naming: files `lowercase-with-hyphens.nix`, nix vars/options `camelCase`, env
vars/secrets `SCREAMING_SNAKE_CASE`, entry points `default.nix`. Hosts use
astronomy names.

## Flake inputs (tack)

Inputs are pinned in `.tack/pins.toml` — there is no `flake.lock`. **Never run
`nix flake update`.** Use `tack update` (needs `GH_TOKEN` from `gh auth login`).
Use `gh:owner/repo` shorthand and pin exact commits with `?rev=<sha>`.

## Common Workflows

- Test changes: `git add -A && nixos-rebuild dry-build --flake .#<hostname>`
- Apply locally: `sudo nixos-rebuild switch --flake .#<hostname>`
- Deploy remote: `dply .#<hostname>`; rollback with
  `ssh <hostname> sudo nixos-rebuild switch --rollback`
- New secrets: edit the scope's `secrets.sops.yaml` with `sops`, reference via
  `config.sops.secrets.<NAME>.path`, refresh keys with `usops`
- Dev shell: `nix develop` (provides nixfmt, statix, sops, deploy-rs, `dply`,
  `evl`, `usops`)

## Module Pattern

Standard custom-module shape: `options.<path>` with `lib.mkOption` /
`lib.mkEnableOption`, then `config = lib.mkIf cfg.enable { ... }`. Register
new modules in the module directory's `default.nix`.
