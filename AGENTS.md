# AI Agent Instructions for NixOS Configuration Repository

> **Purpose**: This document provides comprehensive guidance for AI agents working on this flake-based NixOS configuration repository. It serves as the primary reference for understanding structure, conventions, and workflows.

## 🎯 Quick Start for AI Agents

When first starting work on this repository:

1. **Read this file completely** - Understand the structure and rules
2. **Check `.editorconfig`** - Follow formatting standards (tabs, size 2)
3. **Review `flake.nix`** - Understand the host configurations
4. **Use `nixfmt` (`pkgs.nixfmt`)** - For all Nix code formatting (`nixfmt-rfc-style` is now an alias for `pkgs.nixfmt`)
5. **Test with `nixos-rebuild dry-build`** - Before any changes
6. **Verify with NixOS MCP** - Always check package names and options via the MCP server (channel: `unstable`) before writing Nix code

## 🔒 Critical Rules (Never Break These)

1. **Formatting**: Use `pkgs.nixfmt` exclusively - never use other formatters (`nixfmt-rfc-style` is now an alias for `pkgs.nixfmt`)
2. **Indentation**: Use tabs (size 2) as defined in `.editorconfig`
3. **Testing**: Always run `git add -A && nixos-rebuild dry-build --flake .#<hostname>` before applying changes — `git add` is required because Nix flakes only evaluate git-tracked (committed or staged) files; new untracked files are silently ignored
4. **Secrets**: Never commit unencrypted secrets - use SOPS with age encryption
5. **Documentation**: Update relevant docs (this file, README.md) when making structural changes
6. **Self-review**: After completing any task, always evaluate whether AGENTS.md instructions need updating to reflect new patterns, deprecations, or conventions discovered
7. **Consistency**: Follow existing patterns in the codebase
8. **Verify packages and options with MCP**: Before using any package name or NixOS/Home Manager option, always verify it using the NixOS MCP server (see the section below). Never guess package or option names.

## 🔎 Using the NixOS MCP Server

**Always use the NixOS MCP server** before writing Nix code to verify package names, option paths, and Home Manager module availability. This prevents errors from renamed, removed, or misspelled attributes.

### nixpkgs channel

This repository tracks **nixpkgs unstable**. Always pass `channel: "unstable"` when querying the MCP server.

### Common queries

| Goal | MCP action |
|---|---|
| Verify a package name exists | `action: "info", query: "<name>", source: "nixos", type: "packages", channel: "unstable"` |
| Search for packages by keyword | `action: "search", query: "<keyword>", source: "nixos", type: "packages", channel: "unstable"` |
| Check Home Manager options for a program | `action: "search", query: "<program>", source: "home-manager", type: "options"` |
| Check NixOS module options | `action: "search", query: "<option prefix>", source: "nixos", type: "options", channel: "unstable"` |

### Rules

- **Always verify package names** before using them in `pkgs.<name>` or `environment.systemPackages`
- **Always check Home Manager options** before configuring `programs.<name>.*` — options change between releases
- **Prefer Home Manager modules** over raw `home.packages` when a `programs.<name>` module exists
- If a build returns a rename/alias warning for a package, look up the correct name with MCP before fixing it

## 📚 Technology Stack

This is a **production NixOS configuration** managing multiple physical and virtual machines:

- **NixOS Flakes** - Reproducible, declarative system configuration
- **Home Manager** - User environment and dotfiles management
- **SOPS-nix** - Secret management with age encryption
- **Disko** - Declarative disk partitioning (on some hosts)
- **nixos-facter** - Hardware detection and configuration generation
- **deploy-rs** - Remote deployment tooling
- **Terranix + OpenTofu** - Cloud infrastructure and DNS management
- **flake-parts** - Modular flake structure
- **tack** - Flake input pinning (`.tack/pins.toml` replaces flake.lock inputs)
- **Custom modules** - Reusable configuration abstractions

### Key Flake Inputs

Inputs live in `.tack/pins.toml` (managed by [tack](https://github.com/manic-systems/tack)), not in `flake.nix`. `flake.nix` has no `inputs` attribute; the output function resolves pins via `import ./.tack` and merges them with the flake arguments for flake-parts (which requires `inputs.self`).

- `nixpkgs` - NixOS unstable channel
- `home-manager` - User environment management
- `sops-nix` - Secrets encryption
- `disko` - Disk configuration
- `nixos-facter-modules` - Hardware detection
- `deploy-rs` - Remote deployment
- `terranix` - Flake-parts integration for OpenTofu configurations
- `nix-gaming` - Gaming-related packages/patches
- `rust-overlay` - Rust toolchain management

## 🏗️ Repository Architecture

### Directory Structure

```
/etc/nixos/
├── flake.nix              # Main flake entry point - defines all hosts
├── flake.lock             # Locked dependency versions
├── shell.nix              # Development shell configuration
├── .sops.yaml             # SOPS encryption key configuration
├── .editorconfig          # Code style enforcement
│
├── hosts/                 # Per-host configurations
│   ├── meridian/          # Laptop (x86_64-linux)
│   ├── zenith/            # Workstation (x86_64-linux)
│   ├── andromeda/         # NAS/Server (x86_64-linux)
│   ├── aether/            # Hetzner VPS (x86_64-linux)
│   ├── hyperion/          # WSL work laptop (x86_64-linux)
│   ├── voyager/           # Generic host
│   ├── pyxis/             # Live USB rescue stick (never installed anywhere)
│   └── callisto/          # Raspberry Pi 5 (aarch64-linux)
│
├── modules/               # Custom NixOS modules
│   ├── nixos/             # System-level modules
│   │   ├── compose/       # OCI container compose module
│   │   ├── development/   # Dev environment modules
│   │   ├── refind/        # Boot manager config
│   │   └── ...
│   └── flakes/            # Flake-specific modules
│
├── pkgs/                  # Custom package definitions
│   ├── openthread-border-router/
│   ├── refind-minimal/
│   └── default.nix        # Package registry
│
├── secrets/               # SOPS-encrypted secrets (shared)
├── infra/                 # Terranix/OpenTofu infrastructure definitions
├── k8s/                   # Kubernetes manifests (easykubenix)
├── plans/                 # Infrastructure and operational plans (see plans/README.md)
├── profiles/              # Reusable profile modules
├── scripts/               # Utility scripts
├── todo.txt               # Plain-text todo list (todo.txt format) — LOCAL-ONLY: not
│                          # tracked; ignored via .git/info/exclude (never the root .gitignore)
└── users/                 # User-specific configurations
```

### Host Configuration Structure

Each host typically follows this pattern:

```
hosts/<hostname>/
├── default.nix            # Main entry point (imports all modules)
├── configuration.nix      # NixOS system configuration
├── hardware.nix           # Hardware-specific settings
├── facter.json            # Hardware detection output
├── disko.nix              # Disk layout (if using disko)
├── system.nix             # System-level settings
├── user-interface.nix     # GUI/Desktop settings
├── power-management.nix   # Power settings
├── home-assistant.nix     # Service configs
└── secrets/               # Host-specific SOPS secrets
    └── secrets.sops.yaml
```

## 🎨 Naming Conventions

### Hostnames
- **Workstations/Laptops**: Astronomy/space themes (`meridian`, `zenith`, `voyager`)
- **Servers**: Astronomy themes (`andromeda`, `aether`, `callisto`)
- **Special**: `hyperion` (WSL)

### Code Style
- **Files**: `lowercase-with-hyphens.nix`
- **Nix variables**: `camelCase` (e.g., `myVariable`, `userName`)
- **Options**: `camelCase` (e.g., `services.myService.enableFeature`)
- **Environment variables**: `SCREAMING_SNAKE_CASE` (e.g., `API_KEY`)
- **Secrets**: `SCREAMING_SNAKE_CASE` (e.g., `DATABASE_PASSWORD`)
- **Entry points**: Always `default.nix`

### File Naming
- Module files: `service-name.nix`
- Hardware configs: `hardware.nix`, `facter.json`
- System configs: `configuration.nix`, `system.nix`
- Secrets: `secrets.sops.yaml`

## 🔧 Common Development Tasks

### Adding a New Host

1. Create host directory: `hosts/<hostname>/`
2. Create `default.nix` that imports necessary modules:
   ```nix
   { inputs, outputs, config, lib, pkgs, ... }:
   {
     imports = [
       inputs.nixos-facter-modules.nixosModules.facter
       ./hardware.nix
       ./configuration.nix
     ];
   }
   ```
3. Generate hardware config with nixos-facter:
   ```bash
   nixos-facter | tee hosts/<hostname>/facter.json
   ```
4. Create `hardware.nix` to import facter output:
   ```nix
   { config, ... }:
   {
     facter.reportPath = ./facter.json;
   }
   ```
5. Add to `flake.nix` imports section
6. If using secrets, add age key to `.sops.yaml`

### Adding a New Service Module

1. Create module file: `modules/nixos/<service>/default.nix`
2. Define options using `lib.mkOption` and `lib.mkEnableOption`
3. Register in `modules/nixos/default.nix`
4. Use in host configuration by enabling the service

Example module structure:
```nix
{
  lib,
  config,
  pkgs,
  ...
}:
{
  options.services.myService = {
    enable = lib.mkEnableOption "My custom service";
    
    port = lib.mkOption {
      type = lib.types.port;
      default = 8080;
      description = "Port to listen on";
    };
    
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.myPackage;
      description = "Package to use for the service";
    };
  };
  
  config = lib.mkIf config.services.myService.enable {
    # Implementation here
    systemd.services.myService = {
      description = "My Service";
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        ExecStart = "${config.services.myService.package}/bin/myservice";
        Restart = "on-failure";
      };
    };
  };
}
```

### Creating Custom Packages

1. Create package directory: `pkgs/<package-name>/`
2. Create `default.nix` with package definition
3. Register in `pkgs/default.nix`:
   ```nix
   {
     myPackage = pkgs.callPackage ./my-package { };
   }
   ```
4. Add to overlay in `flake.nix` if needed

Example package:
```nix
{
  lib,
  stdenv,
  fetchFromGitHub,
}:

stdenv.mkDerivation rec {
  pname = "package-name";
  version = "1.0.0";
  
  src = fetchFromGitHub {
    owner = "owner";
    repo = "repo";
    rev = "v${version}";
    sha256 = lib.fakeSha256; # Replace after first build
  };
  
  nativeBuildInputs = [ ];
  buildInputs = [ ];
  
  meta = with lib; {
    description = "Short description";
    homepage = "https://example.com";
    license = licenses.mit;
    maintainers = [ ];
    platforms = platforms.linux;
  };
}
```

### Managing Secrets with SOPS

**CRITICAL**: All secrets must be encrypted with age before committing.

#### Secret Scopes (defined in `.sops.yaml`)
- `hosts/<hostname>/secrets/` - Host-specific secrets (only that host + admin)
- `secrets/` - Shared secrets (all hosts + admin)
- `k8s/` - Kubernetes secrets (specific hosts + admin)

#### Adding a New Secret

1. Create/edit the appropriate SOPS file:
   ```bash
   # For host-specific secrets
   sops hosts/<hostname>/secrets/secrets.sops.yaml
   
   # For shared secrets
   sops secrets/secrets.sops.yaml
   ```

2. Define the secret in a Nix configuration:
   ```nix
   { config, ... }:
   {
     sops.secrets.MY_SECRET = {
       owner = config.users.users.michael.name;
       group = config.users.users.michael.group;
       mode = "0400";
       sopsFile = ./secrets/secrets.sops.yaml;
     };
   }
   ```

3. Reference the secret path:
   ```nix
   services.myService.passwordFile = config.sops.secrets.MY_SECRET.path;
   ```

#### Age Keys
- User key: `age1chvcefkzfesskrs2vf7sp9fjktpx5z8qc4ggksuwfn483fwpjvxsv88jpa` (michael)
- Each host has its own age key in `.sops.yaml`
- Keys are automatically added for the appropriate scope

#### Updating Secret Keys
When adding a new host or user to existing secrets:
```bash
usops  # Updates all SOPS files with current keys from .sops.yaml
```

### Backups (restic → Hetzner Storage Box)

Hosts back up to the Hetzner Storage Box with `services.restic.backups.*` (see
`hosts/aether/backup.nix`). Each backup method gets its **own sub-account** so they
are isolated from each other: `u560578-sub1` (home `longhorn/`) is Longhorn's and has
SSH disabled; `u560578-sub2` (home `restic/`) is dedicated to restic and was created via
the Hetzner API (`POST /storage_boxes/543132/subaccounts` with `ssh_enabled` +
`reachable_externally`). All sub-accounts are managed in `infra/hcloud-storage-box.nix`
(terranix); `u560578-sub3` (home `manual-backup/`) holds hand-saved backups (Wii NAND,
DVD rips) and is mounted lazily via sshfs automount on meridian and zenith through the
`storagebox-manual` dendritic module (`dendritic-modules/services/storagebox-manual.nix`,
imported in each host's `default.nix`) — nothing connects at boot, the first access to the
mount point mounts it, and systemd unmounts it after the idle timeout. The pattern:

- Repository: `sftp:<ssh-alias>:restic/<host>` — the sub-account is chrooted, so paths
  are relative to its home. SSH/SFTP runs on **port 23** (not 22).
- `programs.ssh.hosts.<alias>` holds HostName/User/Port 23/IdentityFile so restic's sftp
  backend (which runs `ssh <host> -p <port> -s sftp`) picks it up; `programs.ssh.knownHosts`
  pins the host key (Hetzner publishes one ED25519 fingerprint for all Storage Boxes:
  `SHA256:XqONwb1S0zuj5A1CDxpOSuD2hnAArV1A3wKY7Z3sdgM` — verify with `ssh-keyscan -p 23`).
- The private key, the restic repo password and the sub-account password live in the
  host's SOPS file (`STORAGEBOX_RESTIC_SSH_KEY` mode 0600, `RESTIC_REPO_PASSWORD`,
  `STORAGEBOX_RESTIC_SUBACCOUNT_PASSWORD`). The public key is installed on the
  sub-account with `cat key.pub | ssh -p 23 <sub>@<sub>.your-storagebox.de install-ssh-key`.
- SQLite databases of running services are staged with `sqlite3 <db> ".backup ..."` in
  `backupPrepareCommand` and the live files are excluded — file-level copies of a live
  WAL database can lose recent commits. RocksDB (stalwart) is crash-safe, so a plain
  file-level backup is fine there.

### Binary cache (ncps) and cache router (ncro)

Every host that imports the shared nix module (`dendritic-modules/nix.nix`, so
everything except pyxis) gets:

- **ncro** (Nix Cache Route Optimizer) on `127.0.0.1:8642` as the *only*
  substituter. It races all configured upstream caches per narinfo and caches
  routing decisions in SQLite; it is socket-activated, so the nix daemon never
  loses its substituter even mid-crash. `nix.settings.substituters` is
  mkForce'd to ncro's listen address.
- a **post-build-hook** pushing every locally-built path to ncps on andromeda
  (`nix copy --to http://andromeda:8501/upload`). Nix exec's the hook directly
  (no shell), so it must be a single script path — the shared nix module builds
  it with `pkgs.writeShellScript`. Inside the script, `|| true` is required: a
  failing post-build-hook blocks further builds.

ncps runs only on andromeda (`hosts/andromeda/ncps.nix`): a push store for
locally-built paths and future CI closures, storing under `/mnt/longhorn/ncps`
— same filesystem as Longhorn (588G free of 954G), capped at 20G with a daily
03:00 LRU run, CDC chunk-dedup enabled. ncps hard-requires at least one
upstream URL, so cache.nixos.org is its single pull-through upstream: behind
ncro this is mostly inert for cold paths (ncro's races are answered faster by
public caches) while making hot public paths LAN-servable. It re-signs
everything as `ncps-andromeda`; the secret lives in andromeda's SOPS file as
`NCPS_SECRET_KEY`, the public key is pinned as ncro's priority-1 upstream so
the whole fleet trusts it automatically. The public cache list is defined once
as `cacheUpstreams` in the shared nix module and derives both ncro's upstream
races and `nix.settings.trusted-public-keys`. Manual push from any machine:
`nix copy --to http://andromeda:8501/upload <store-path>`.

### Using the Custom OCI Compose Module

This repository has a custom module for docker-compose-like container definitions:

```nix
{
  virtualisation.oci-containers.compose.myService = {
    enable = true;
    
    networks.myNetwork = {
      driver = "bridge";
    };
    
    containers.app = {
      image = "myapp:latest";
      ports = [ "8080:8080" ];
      environment = {
        APP_ENV = "production";
      };
      volumes = [
        "/host/path:/container/path:ro"
      ];
      networks.myNetwork = { };
    };
    
    containers.database = {
      image = "postgres:16";
      environment = {
        POSTGRES_PASSWORD_FILE = config.sops.secrets.DB_PASSWORD.path;
      };
      volumes = [
        "postgres_data:/var/lib/postgresql/data"
      ];
      networks.myNetwork = { };
    };
  };
}
```

## 🛠️ Development Environment

### Entering the Dev Shell

The repository provides a development shell with all necessary tools:

```bash
# Option 1: Manual
nix develop

# Option 2: Automatic with direnv (if .envrc exists)
direnv allow
```

### Available Tools in Dev Shell

**Nix Utilities:**
- `nixpkgs-fmt` - Nix formatter
- `nixfmt` (`pkgs.nixfmt`) - RFC-style Nix formatter (preferred, `nixfmt-rfc-style` is now an alias)
- `statix` - Linter for anti-patterns
- `nix-output-monitor` (nom) - Better build output
- `nix-tree` - Visualize dependency trees
- `nix-init` - Quick package scaffolding
- `nixos-facter` - Hardware detection

**Note:** `nixos-generators` is deprecated/archived (Jan 2026) — image building moved into nixpkgs (`config.system.build.isoImage` for ISOs, `nixos-rebuild build-image` for other variants). See `hosts/pyxis` for the live-ISO pattern.

**Deployment & Secrets:**
- `deploy-rs` - Remote deployment
- `sops` - Secret management
- `ssh-to-age` - Convert SSH keys to age

**Custom Commands:**
- `dply <hostname>` - Deploy to remote server with pretty output
- `evl <hostname>` - Evaluate NixOS configuration
- `usops` - Update all SOPS secrets with current keys

### Testing Changes

Nix flakes only include **git-tracked files** (committed or staged). New files that haven't been added to git will be silently ignored, causing confusing "file not found" import errors.

**Always stage new files before building:**

```bash
# Stage any new or modified files first
git add -A   # or: git add <specific-file>

# Then dry-build to verify
nixos-rebuild dry-build --flake .#<hostname>
```

This does **not** require committing — staging alone is sufficient for the flake evaluator to see the files.

Full verification workflow:

1. **Stage changes** (required for new files):
   ```bash
   git add -A
   ```

2. **Dry build** (check for errors):
   ```bash
   nixos-rebuild dry-build --flake .#<hostname>
   ```

3. **Build without switching** (create result symlink):
   ```bash
   nixos-rebuild build --flake .#<hostname>
   ```

4. **Evaluate specific options**:
   ```bash
   nix eval .#nixosConfigurations.<hostname>.config.system.build.toplevel
   nix eval .#nixosConfigurations.<hostname>.config.networking.hostName
   ```

5. **Check flake**:
   ```bash
   nix flake check
   nix flake metadata
   ```

### Applying Changes Locally

```bash
# Switch to new configuration
sudo nixos-rebuild switch --flake .#<hostname>

# Test configuration (switch but rollback on reboot)
sudo nixos-rebuild test --flake .#<hostname>

# Boot into new configuration (doesn't activate immediately)
sudo nixos-rebuild boot --flake .#<hostname>
```

### Deploying to Remote Hosts

```bash
# Using the custom deploy command (with pretty output)
dply .#<hostname>

# Using deploy-rs directly
deploy .#<hostname>

# Deploy all hosts
deploy .
```

#### deploy-rs and the binary cache

The `deploy-rs` tack pin contributes only its Nix lib and overlay
(`activate.nixos`, `deployChecks`); neither the CLI nor the `activate` binary
embedded in deploy profiles comes from the upstream flake build (it is
compiled from the flake checkout via `sourceByRegex`, never cached). The
flake-parts module (`dendritic-modules/options/flake-parts/deploy-rs.nix`)
therefore applies `inputs.deploy-rs.overlays.default` onto the pinned nixpkgs
and overrides the package to `pkgs.deploy-rs` (the overlay trick from the
upstream README's "Overall usage" section). Profile builds then substitute
`activate` from cache.nixos.org instead of compiling Rust locally, and the dev
shell CLI and the embedded `activate` binary are always the same derivation.
Hosts reference the lib via `config.deploy.lib.<system>.activate.nixos` —
never via `inputs.deploy-rs.lib`.

## 📝 Code Patterns and Best Practices

### Module Structure

Follow this standard pattern for all custom modules:

```nix
{
  lib,
  config,
  pkgs,
  ...
}:

let
  cfg = config.services.myService;
in
{
  options.services.myService = {
    enable = lib.mkEnableOption "my service";
    
    # More options...
  };
  
  config = lib.mkIf cfg.enable {
    # Implementation
  };
}
```

### Using `lib` Functions

Common patterns:
- `lib.mkIf condition { }` - Conditional configuration
- `lib.mkDefault value` - Default value (can be overridden)
- `lib.mkForce value` - Force value (high priority)
- `lib.mkMerge [ ]` - Merge attribute sets
- `lib.mkBefore [ ]` - Insert before existing list items
- `lib.mkAfter [ ]` - Insert after existing list items
- `lib.optional condition value` - Conditionally include value in list
- `lib.optionalAttrs condition { }` - Conditionally include attributes

### Home Manager Integration

New shared application modules can be exported as `flake.homeModules.<name>` from
`dendritic-modules/programs/` and selected with `self.homeModules.<name>` in each
host's `home-manager.users.michael.imports`. The Thunderbird module follows this
pattern for Meridian and Zenith, using a dedicated `michael` profile and the
Home Manager email, calendar and contact account modules. Credentials stay in
Thunderbird's local password store and are entered interactively on first use.
Its companion `nixosModules.thunderbird` provides the SOPS password secret used
by the accounts' `passwordCommand` options via `osConfig`; the Thunderbird module
currently ignores those commands, so they do not populate its password store.

OpenCode's `homeModules.opencode-copilot` imports the shared `homeModules.opencode`
and overrides its model selections for Hyperion. Keep reusable agent prompts in
`dendritic-modules/programs/opencode/agents/` and their default models in
`programs.opencode.settings.agents`, so host variants can select different
providers without duplicating agent files. Copilot authentication is interactive
through OpenCode's `/connect`, not stored in Nix.

The shared OpenCode module installs Google's `modern-web-guidance` skill from a
commit-pinned upstream `SKILL.md` using `programs.opencode.skills`. Update the
revision and hash together when refreshing the skill. Its searches use the latest
npx package, and `programs.opencode.extraPackages` supplies Node.js to OpenCode.

#### Hyprland (Lua config)

Hyprland (>= 0.55) is configured in Lua via home-manager's
`wayland.windowManager.hyprland` module with `configType = "lua"`, which
generates `$XDG_CONFIG_HOME/hypr/hyprland.lua`. Hyprlang is deprecated and will
be dropped upstream. `configType` must be set explicitly because these hosts
predate stateVersion 26.05. Shared config lives in
`dendritic-modules/desktop-environment/hyprland.nix` (`homeModules.hyprland`);
host-specific monitors/binds are merged in from `users/michael/<host>/`.
The polkit agent is `hyprpolkitagent`, enabled via Home Manager's
`services.hyprpolkitagent.enable` (binds to `graphical-session.target`, which
UWSM activates) — do not autostart it through `execOnce` or install
`polkit_gnome`. `wl-clipboard` is kept in the module's `home.packages` so
`wl-copy`/`wl-paste` are in PATH.

When adding settings, each `settings.<name>` attribute renders as an
`hl.<name>(...)` call. Use the idioms already defined there:
- `mkBind { keys, dispatcher, flags ? null }` for `hl.bind(...)` entries
  (dispatcher is a raw Lua expression, e.g. `execCmd "kitty"` or
  `"hl.dsp.window.close()"`); hyprlang bind flags (`bindm`, `bindel`, ...) are
  now `flags` attrsets like `{ mouse = true; }` / `{ repeating = true; locked = true; }`
- `execOnce [ ... ]` for startup commands (replaces `exec-once`; renders an
  `hl.on("hyprland.start", ...)` hook — list entries from other modules merge
  into separate hooks)
- `window_rule` with `match.class`/`match.title` attrsets (not `windowrule`
  strings), `config` attrset for the old variable categories, and
  `lib.generators.mkLuaInline` (available in both the NixOS and Home Manager
  `lib`) for raw Lua values

Home Manager configs typically live in:
- `users/<username>/` - User-specific Home Manager configs
- Imported in host `default.nix` or `configuration.nix`

Example:
```nix
{
  home-manager.users.michael = { ... }: {
    home.packages = with pkgs; [
      firefox
      vscode
    ];
    
    programs.git = {
      enable = true;
      userName = "Michael";
      userEmail = "michael@example.com";
    };
  };
}
```

### Systemd Services

Pattern for creating systemd services:

```nix
{
  systemd.services.myService = {
    description = "My Service";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.myPackage}/bin/myservice";
      Restart = "on-failure";
      RestartSec = "5s";
      
      # Security hardening
      DynamicUser = true;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    };
  };
}
```

### Networking Configuration

```nix
{
  networking = {
    hostName = "hostname";
    domain = "example.com";
    
    firewall = {
      enable = true;
      allowedTCPPorts = [ 22 80 443 ];
      allowedUDPPorts = [ ];
    };
    
    interfaces.eth0.ipv4.addresses = [{
      address = "192.168.1.100";
      prefixLength = 24;
    }];
  };
}
```

## 🚀 Deployment Workflows

### Local Development Workflow

1. Make changes to configuration files
2. Format with `nixfmt <file>`
3. Stage changes: `git add -A` (required — flakes only see git-tracked files)
4. Test build: `nixos-rebuild dry-build --flake .#<hostname>`
5. Review changes carefully
6. Apply: `sudo nixos-rebuild switch --flake .#<hostname>`
7. Verify system is working correctly
8. Commit changes to git

### Remote Deployment Workflow

1. Make changes locally
2. Stage and test: `git add -A && nixos-rebuild dry-build --flake .#<hostname>`
3. Commit changes to git
4. Deploy: `dply .#<hostname>`
5. Monitor deployment output
6. Verify remote system via SSH
7. If issues occur, rollback: `ssh <hostname> sudo nixos-rebuild switch --rollback`

### Building the Live USB Rescue ISO

The rescue stick host (`hosts/pyxis`) is never built with `nixos-rebuild` or deployed —
it only produces a bootable ISO image (nixos-generators is deprecated; image building
lives in nixpkgs now):

```bash
nix build .#pyxis-iso
# result/iso/nixos-pyxis-*-x86_64-linux.iso — dd it to a USB stick
```

The ISO host has no deploy-rs node and no SOPS secrets by design: a lost USB stick
must not leak anything, and being a live medium it enforces its own ephemeral
filesystem layout via `mkImageMediaOverride` from the upstream
`installation-cd-graphical-base` module.

### Updating Dependencies

Inputs are pinned by tack in `.tack/pins.toml`; the resolved revisions live in
`.tack/pins.lock.json`. There is no `flake.lock` — never run `nix flake update`.

```bash
# Update all pins (needs a GitHub token: `gh auth login` once, then export GH_TOKEN="$(gh auth token)")
tack update   # or: nix run nixpkgs#tack -- update

# Update specific pin
tack update nixpkgs

# Update and rebuild
tack update && nixos-rebuild build --flake .#<hostname>
```

Conventions in `.tack/pins.toml`:

- Use the `gh:` shorthand for GitHub URLs (`gh:owner/repo[/ref]`), not `github:`
- Pin exact commits with `?rev=<full-sha>` in the url, not a sha in the path
- `[all_follow] nixpkgs = "nixpkgs"` makes every pin's `nixpkgs` input follow the
  top-level pin; opt out per pin with `exclude_follow = ["nixpkgs"]` (currently
  `determinate`, which must keep its own nixpkgs to stay on nix 2.31, and
  `nixos-raspberrypi`, which builds its rpi modules against its own nixpkgs rev)
- `tack` is available in the dev shell (`nix develop`)

### flake-parts + tack interplay

flake-parts derives perSystem's default `pkgs` from `inputs'`, which is built
from `self.inputs` — the **lock file** inputs — not the `inputs` attrset passed
to `mkFlake`. Because tack keeps `flake.lock` empty, that lookup finds nothing
and `nix develop` / `perSystem` evaluation fails with "The flake does not have
a `nixpkgs` input". `flake.nix` therefore passes the real flake output args
(incl. `self`) merged over the tack pins as `inputs` to `mkFlake`, and contains
an inline imports module setting `perSystem._module.args.pkgs` from the
tack-resolved `nixpkgs` pin. Do not remove either — both are required.
Nothing may use the `inputs'` module argument (it stays empty under tack);
use plain `inputs` instead.

## 🐛 Debugging and Troubleshooting

### Common Issues

**Build fails with "attribute missing":**
- Check for typos in option names
- Verify module is imported
- Check if option exists: `nix eval .#nixosConfigurations.<hostname>.options.services.myService`

**Secret decryption fails:**
- Verify age key exists: `ls -la /etc/ssh/ssh_host_ed25519_key`
- Check `.sops.yaml` includes the host key
- Update secret keys: `usops`

**Service fails to start:**
- Check logs: `journalctl -u service-name -f`
- Verify systemd config: `systemctl cat service-name`
- Check file permissions on secret paths

**Build is slow:**
- Use binary cache: Check `nixConfig` in `flake.nix`
- Use `nom` for better build output: `nom build .#nixosConfigurations.<hostname>.config.system.build.toplevel`
- Enable parallel builds: `nix.settings.max-jobs` in config

### Useful Debug Commands

```bash
# View system configuration
nixos-option <option-path>

# Check what's currently running
systemctl status

# View recent system logs
journalctl -b

# List generations
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system

# Compare configurations
nix store diff-closures /nix/var/nix/profiles/system-{42,43}-link

# View dependency tree
nix-tree /run/current-system

# Check flake metadata
nix flake metadata
nix flake show
```

## 📋 Code Review Checklist

When reviewing changes (for AI agents or humans):

- [ ] Code is formatted with `nixfmt` (`pkgs.nixfmt`)
- [ ] Indentation uses tabs (size 2)
- [ ] No syntax errors: `nix flake check`
- [ ] Builds successfully: `nixos-rebuild dry-build --flake .#<hostname>`
- [ ] Secrets are encrypted with SOPS (no plaintext secrets)
- [ ] Options have proper types and descriptions
- [ ] Module follows standard structure (options → config with mkIf)
- [ ] Systemd services have proper `after`, `wantedBy`, and `serviceConfig`
- [ ] Documentation updated if needed (README.md, this file)
- [ ] Commit message is descriptive
- [ ] Changes follow existing patterns in the codebase

## 🔍 Useful References

### Official Documentation
- [NixOS Manual](https://nixos.org/manual/nixos/stable/)
- [Nixpkgs Manual](https://nixos.org/manual/nixpkgs/stable/)
- [Home Manager Manual](https://nix-community.github.io/home-manager/)
- [Nix Flakes](https://nixos.wiki/wiki/Flakes)
- [SOPS-nix](https://github.com/Mic92/sops-nix)

### Repository-Specific
- `README.md` - Repository overview and quick start
- `.github/copilot-instructions.md` - Detailed agent instructions (original version)
- `flake.nix` - Main flake configuration
- `.sops.yaml` - Secret encryption configuration
- `.editorconfig` - Code style settings

### Search Tools
- [NixOS Options Search](https://search.nixos.org/options)
- [NixOS Packages Search](https://search.nixos.org/packages)
- [Home Manager Options](https://nix-community.github.io/home-manager/options.xhtml)

## 🎓 Learning Resources for AI Agents

When you encounter unfamiliar patterns:

1. **Search the codebase**: Look for similar examples
   ```bash
   grep -r "pattern" hosts/ modules/
   ```

2. **Check existing modules**: See how others are structured
   ```bash
   ls -la modules/nixos/
   ```

3. **Evaluate options**: See what's available
   ```bash
   nix eval .#nixosConfigurations.<hostname>.options.<path>
   ```

4. **Read the source**: nixpkgs source is your friend
   ```bash
   # View nixpkgs source for a module
   nix eval nixpkgs#nixosModules.<module>.meta.doc
   ```

## 📌 Final Notes

- **This is a production system**: Changes affect real machines. Test thoroughly.
- **Secrets are sensitive**: Never log, print, or expose secret values.
- **Follow conventions**: Consistency makes maintenance easier.
- **Document changes**: Help future contributors understand your decisions.
- **Ask when uncertain**: Better to ask than to break a working system.

---

**Last Updated**: 2026-11-01
**Maintainer**: Michael  
**Repository**: https://github.com/MasterMidi/nixos-config

For issues or questions, refer to README.md or check existing code patterns.
