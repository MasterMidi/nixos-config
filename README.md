<div align="center">
<img src="https://raw.githubusercontent.com/NixOS/nixos-artwork/master/logo/nix-snowflake-colours.svg" width="96px" height="96px" />

[![](https://readme-typing-svg.demolab.com/?font=JetBrains+Mono&size=32&duration=3000&pause=1000&color=EBDBB2&center=true&vCenter=true&random=false&width=435&lines=My+NixOS+config)](https://git.io/typing-svg)

<img src="https://raw.githubusercontent.com/catppuccin/catppuccin/main/assets/palette/macchiato.png" width="600px" /> <br>

<!-- spacer -->
<p></p>

[![](https://img.shields.io/github/issues/MasterMidi/nixos-config?color=d8a657&labelColor=32302f&style=for-the-badge)](https://github.com/MasterMidi/nixos-config/issues)
[![](https://img.shields.io/github/stars/MasterMidi/nixos-config?color=d3869b&labelColor=32302f&style=for-the-badge)](https://github.com/MasterMidi/nixos-config/stargazers)
[![](https://img.shields.io/github/repo-size/MasterMidi/nixos-config?color=ea999c&labelColor=32302f&style=for-the-badge)](https://github.com/MasterMidi/nixos-config)
[![](https://img.shields.io/static/v1.svg?style=for-the-badge&label=License&message=GLWTS&logoColor=d3869b&colorA=313244&colorB=cba6f7)](https://github.com/MasterMidi/nixos-config/blob/main/.github/LICENSE)
[![](https://img.shields.io/badge/NixOS-unstable-blue.svg?style=for-the-badge&labelColor=32302f&logo=NixOS&logoColor=white&color=7daea3)]()
[![](https://img.shields.io/github/last-commit/MasterMidi/nixos-config?style=for-the-badge&color=d8a657&labelColor=32302f)]()

<br>
</div>

## 📋 Overview

This repository contains my personal NixOS configurations for multiple machines, managed using Nix flakes. The configuration is structured to support both desktop and server systems with shared modules for common functionality.

### 🖥️ Machines

#### Desktops
- **jason** - Desktop workstation (x86_64-linux)
- **daniel** - Desktop workstation (x86_64-linux)

#### Servers
- **andromeda** - Server (x86_64-linux)
- **nova** - Server with declarative disk configuration (x86_64-linux)
- **pisces** - Raspberry Pi server (aarch64-linux, commented out)

All configurations use:
- **NixOS unstable** channel
- **Home Manager** for user environment management
- **Flake-based** configuration for reproducibility
- **Secret management** with sops-nix

## 🚀 Getting Started

### Prerequisites

- NixOS installed on your system
- Nix flakes enabled in your configuration
- Git for cloning the repository

### Initial Setup

1. **Clone the repository:**
   ```sh
   git clone https://github.com/MasterMidi/nixos-config.git
   cd nixos-config
   ```

2. **Enter the development shell (optional but recommended):**
   ```sh
   nix develop
   # or if you have direnv installed:
   direnv allow
   ```

### OpenCode and Jujutsu

OpenCode discovers the [vendored `jj-guide`](.opencode/skills/jj-guide/SKILL.md)
from this checkout. Its workspace workflow uses sibling directories, such as
`nixos-my-feature` next to `nixos`. The [OpenCode workspace guard](.opencode/plugins/jj-workspace-guard/)
blocks `jj workspace forget` and `jj workspace remove` without an explicit name.
Named calls are not blocked by this guard. It checks OpenCode shell command
text, not commands hidden in scripts or commands run in your own terminal.

### Building a Configuration

To build a specific machine configuration:

```sh
# Build a configuration
nixos-rebuild build --flake .#<machine-name>

# Examples:
nixos-rebuild build --flake .#jason
nixos-rebuild build --flake .#daniel
nixos-rebuild build --flake .#nova
```

Meridian's DisplayLink package fetches its pinned installer directly from
Synaptics. Review and accept the [DisplayLink EULA](https://www.synaptics.com/products/displaylink-usb-graphics-software-ubuntu-63)
before building. For a local-only build, disable the fleet cache upload hook
and mask `ncps-upload.service` before building or deploying this configuration:
the hook normally enqueues locally built paths and their dependencies in
`/var/lib/ncps-upload`, and the service uploads them asynchronously. Failed
jobs are preserved as `.failed` files for manual retry; remove any queued
`.paths` files you do not want uploaded later.

### Applying a Configuration

To switch to a new configuration:

```sh
# Switch to new configuration
sudo nixos-rebuild switch --flake .#<machine-name>

# Example:
sudo nixos-rebuild switch --flake .#jason
```

### Building SD Card Images (Raspberry Pi)

To build SD card images for Raspberry Pi systems:

```sh
nom build .#images.pisces
```

### Deployment to Remote Servers

This configuration supports remote deployment using lollypops:

```sh
# Deploy to a remote server
nix run .#deploy -- <machine-name>

# Or using the development shell command:
dply <machine-name>
```

## 📁 Repository Structure

```sh
.
├── flake.nix              # Flake entry, defines all hosts
├── inventory/             # Fleet inventory: shared global state
│   ├── data/              #   Pure data files: hosts, networks, domains, storage, maintenance, meta
│   ├── modules/           #   Strict schema: option types for every key in data/
│   ├── assertions/        #   One { assertion, message } module per data file
│   ├── lib.nix            #   Pure helpers: parse/compare + systemd/cron formats
│   └── default.nix        #   lib.evalModules merge; throws once; exposes flake.inventory
├── hosts/<hostname>/      # Per-host configs (astronomy names)
├── dendritic-modules/     # All shared aspects: nixos + home-manager modules,
│                          # user profiles (users/) and custom packages, loaded
│                          # by import-tree; `_`-prefixed paths are ignored and
│                          # hold plain module/package bodies for an aspect
├── secrets/               # Shared SOPS secrets (per-host under hosts/<h>/secrets)
├── infra/                 # Terranix/OpenTofu
├── k8s/                   # easykubenix flake outputs (default.nix) and cluster config (cluster.nix)
└── scripts/               # Utility scripts
```

### 🌐 Fleet Inventory

`inventory/` holds stable, non-secret facts shared by NixOS configs, k8s
manifests and Terranix: hostnames, IPs, domains, network CIDRs and the
nightly maintenance window (22:00–06:00) with staggered job slots. Data
files in `inventory/data/` are pure data; `inventory/modules/` is a fully
strict schema (undeclared keys are eval errors), and each data file has a
matching module in `inventory/assertions/` (`assertions/hosts.nix` guards
`data/hosts.nix`) that asserts its invariants — address uniqueness, CIDR
overlap, zone consistency, slot staggering — with the pure helpers from
`inventory/lib.nix`. `inventory/default.nix` merges everything with
`lib.evalModules` and fails evaluation with all violations listed at once.
It is exposed as the `flake.inventory` output; NixOS modules reach it via
the `self` specialArg (`self.inventory`), Terranix via `extraArgs.inventory`
and easykubenix via `specialArgs.inventory`. `inventory.lib` turns the
maintenance window/slots into systemd `OnCalendar`/`RandomizedDelaySec`
and cron expressions so heavy jobs never start in a herd. No secrets, no
provider-generated IDs — those stay in sops and OpenTofu state.

## 🛠️ Development Tools

The development shell includes various tools for working with NixOS configurations:

- **nixfmt** - Nix code formatter (`nix fmt` formats the tree)
- **statix** - Linting and anti-pattern detection
- **nix-output-monitor (nom)** - Better build output
- **nix-tree** - Visualize nix store
- **deploy-rs** - Deployment tool
- **sops** - Secret management
- **nixos-generators** - Generate various system images **(deprecated: see `hosts/pyxis` for the nixpkgs-native live-ISO pattern)**

### Jujutsu merges and checks

With the Home Manager Jujutsu config active, `jj new main feature` starts a
merge change described as `Merge feature into main`. The first parent is the
destination; additional parents appear in order. Parent names prefer local
bookmarks, then remote bookmarks, then short change IDs. Single-parent changes
still start without a description, and `jj new -m ...` overrides the template.

From the repository root in `nix develop`:

```sh
# Format changed Nix files in the working-copy change and any descendants.
jj --config-file .jj-tools.toml fix -s @

# Lint Nix files in the working-copy revision without rewriting changes.
lint-nix

# Or lint a different revision.
lint-nix -r main
```

### Available Commands

When in the development shell:

```sh
# Update flake inputs
nix-update

# Deploy to remote server
dply <machine-name>

# Evaluate a configuration
evl <machine-name>

# Update sops secrets
usops
```

## 🔐 Secret Management

Secrets are managed using [sops-nix](https://github.com/Mic92/sops-nix). The secrets are encrypted and stored in the `secrets/` directory.

### Aether mail server

`hosts/aether/mailserver.nix` runs the enterprise-compiled
`pkgs.stalwart_1.override { stalwartEnterprise = true; }` (Community
features while unlicensed; the `Enterprise` settings object only needs a
license key later) using a manual `stalwart.service`, because the nixpkgs
`services.stalwart` module targets v0.15. The v1 datastore configuration,
declarative settings plan, RocksDB database, CLI schema cache and unpacked
WebUI live under `/var/lib/stalwart`, owned by the `stalwart` system user
with fixed uid/gid 209. `XDG_CACHE_HOME` points to its `cache` subdirectory
so the CLI can run under the system account without a writable home
directory. The v0.16-to-v1 migration (copy-based, via nixpkgs'
`stalwart-migrate-enterprise`) is documented in
`docs/plans/stalwart-v1-migration.md`; the v0.16 store has been removed after a
verified migration, so a rollback to v0.16 goes through restic history plus
the `stalwart-migrate` state directory, which stays on the host.

Before each start, the service briefly runs the v1 recovery API on port 18080
(not opened in the firewall) and idempotently applies the settings plan with
`stalwart-cli apply`. These declared settings are restored on every restart;
accounts and other settings created in the WebUI remain in the RocksDB
database. ACME continues to manage the mail certificate, with file-backed
certificate references loaded by Stalwart after renewal restarts the service.
Administration is available at `https://mail.mgrlab.dk/admin`, using `admin`
and the existing `STALWART_ADMIN_PASSWORD` SOPS secret through the
recovery-admin mechanism.

### Thunderbird on Meridian and Zenith

`dendritic-modules/programs/thunderbird.nix` exports `homeModules.thunderbird`,
imported for Michael on both hosts. It configures `michael@michael-graversen.dk`
with IMAP over TLS (port 993), SMTP over TLS (port 465), and the Stalwart CalDAV
calendar and CardDAV address book at `mail.mgrlab.dk`. The mail folder mappings,
reply placement, calendar color and timezone match the existing Meridian account.

The companion `nixosModules.thunderbird` decrypts `THUNDERBIRD_MICHAEL_PASSWORD`
from `secrets/thunderbird.sops.yaml`, readable only by Michael. Replace the
encrypted `THUNDERBIRD_MICHAEL_PASSWORD` placeholder using:

```sh
sops secrets/thunderbird.sops.yaml
```

The email, calendar and contact accounts reference this secret through their
`passwordCommand` options. Home Manager's Thunderbird module currently ignores
these commands, so Thunderbird still prompts for the password on first use and
stores it locally.

The default managed profile is `~/.thunderbird/michael`. Mail, calendar events and contacts
are downloaded from the server. The previous profile directories remain available;
to open Meridian's original profile, close Thunderbird and run
`thunderbird --profile ~/.thunderbird/leiuu7s7.default`.

Close Thunderbird before activating the configuration. Home Manager backs up an
existing `profiles.ini` using the `.backup` suffix; if `profiles.ini.backup`
already exists, archive that backup before activation.

## 🎨 Features

- **Home Manager** integration for user environment
- **Git configuration** lives in `dendritic-modules/programs/git.nix` and is enabled through host `default.nix` imports: Meridian and Zenith import `homeModules.git`, while Hyperion (the work-laptop WSL host) imports `homeModules.git-hyperion` to enable GitHub CLI credentials and override the git/jj identity with the work GitHub account (`mgr-solita`).
- **OpenCode on Hyperion** imports `homeModules.opencode-copilot` instead of the shared `homeModules.opencode`. It uses GitHub Copilot models for new sessions and the title, explore, general, and complex agents, while other hosts keep their existing models. On Hyperion, connect the work account in OpenCode with `/connect` → **GitHub Copilot**, then check `/models` for the models available to that account; no Copilot credentials are stored in the Nix configuration.
- **Declarative disk configuration** with disko (nova)
- **Hardware-specific optimizations** using nixos-hardware and nixos-facter
- **Custom modules** for development environments (Rust, .NET, Android)
- **Theming** with nix-colors and custom Firefox/Thunderbird themes
- **Gaming support** via nix-gaming
- **Container orchestration** with custom compose module
- **Network discovery** with Avahi

## 📝 License

This project is licensed under GPL-3 - see the [LICENSE](LICENSE) file for details.

---

*More names for future machines: https://www.reddit.com/r/namenerds/comments/1e4ot95/space_themed_names/*
