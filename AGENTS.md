# AI Agent Instructions for NixOS Configuration Repository

Production NixOS flake config managing multiple machines. This is the primary
agent reference; README.md has the human overview.

For version-control work in a Jujutsu checkout, load the repository's OpenCode
`jj-guide` skill. Create task workspaces next to the main checkout (for example,
`/etc/nixos-my-feature`), never inside it. Verify the target with `jj workspace
list` and pass its name explicitly when forgetting or removing it. If you can't
verify the target, explain the issue and ask the user to handle cleanup manually.

## Global Personal Layer

My personal global agent instructions live at `~/.config/agents/AGENTS.md`,
deployed from this repo by home-manager
(`dendritic-modules/users/_src/michael/common/programs/agents/`) — edit them
there, never in
place. Bridge symlinks expose the same file to OpenCode, Zed and Mistral
Vibe. Cross-project memory lives in `~/.config/agents/memory/` (index:
`MEMORY.md`, one file per topic). This file wins when the two conflict.

## Critical Rules (Never Break These)

1. **Formatting**: `pkgs.nixfmt` only (`nixfmt-rfc-style` is an alias for it).
2. **Indentation**: tabs (size 2) per `.editorconfig`.
3. **Testing**: always run a jj command first (e.g. `jj st`) — jj snapshots the
   working copy on every command, which is what tracks new files; flakes only
   see git-tracked files and untracked files are silently ignored — then
   `nixos-rebuild dry-build --flake .#<hostname>` before applying changes.
   Never `git add` in this colocated repo; jj owns the working copy.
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
├── inventory/         # fleet inventory: shared global state (see below)
├── hosts/<hostname>/  # per-host configs (meridian, zenith, andromeda, aether, hyperion, voyager, pyxis, callisto)
├── dendritic-modules/ # ALL shared aspects: nixos + home-manager modules, user
│                      # profiles, custom packages. Loaded by import-tree; every
│                      # .nix file is a flake-parts module setting
│                      # flake.nixosModules.<name> / flake.homeModules.<name>.
│                      # Paths containing a `/_` segment (e.g. `_src/`, `_vfio/`)
│                      # are ignored by import-tree and hold plain NixOS/HM
│                      # module bodies or package defs referenced by an aspect.
├── secrets/           # shared SOPS secrets; hosts/<h>/secrets/ per host
├── infra/             # terranix/OpenTofu
├── k8s/               # easykubenix flake outputs (default.nix) and cluster config (cluster.nix)
├── docs/              # all workflow artifacts: plans/, designs/, ideas/, runs/,
│                      #   security/, decisions/, _templates/ (see below)
└── .tack/pins.toml    # flake input pins (see below)
```

Naming: files `lowercase-with-hyphens.nix`, nix vars/options `camelCase`, env
vars/secrets `SCREAMING_SNAKE_CASE`, entry points `default.nix`. Hosts use
astronomy names.

## Context Routing

Load only what the task needs: read the "Read first" files, skip the rest.
Area READMEs are the second context layer; keep them short and current.

| Task type | Read first | Skip | Tools |
|---|---|---|---|
| k8s service change | `k8s/README.md`, `k8s/cluster.nix`, `k8s/<service>.nix`, `inventory/data/domains.nix` (its FQDN) | `hosts/*`, `infra/*` | NixOS MCP (unstable) |
| host config change | `hosts/README.md`, `hosts/<host>/` (and its README if present), `inventory/data/hosts.nix` | `k8s/*`, `infra/*` | NixOS MCP |
| user / home-manager change | `dendritic-modules/users/README.md`, the relevant `users-*` aspect under `dendritic-modules/users/` | `k8s/*`, `infra/*` | NixOS MCP |
| new service end-to-end | this file, `docs/plans/README.md`, `k8s/README.md` | — | NixOS MCP |
| infra / terranix | `infra/README.md`, `docs/plans/README.md` | `k8s/*`, `hosts/*` | tofu (dev shell) |
| secrets | the "New secrets" workflow above, the scope's `secrets.sops.yaml` | — | sops, usops |
| security audit | the `security-audit` skill (`dendritic-modules/programs/agent-skills/security-audit/`, manually invoked only) — multi-target: detects what is audited (code repo, NixOS config, k8s cluster, IaC, reachable hosts) and dispatches only the relevant area agents (`agents/`); shared method knowledge in `assets/reference/`; output `docs/security/<YYYY-MM-DD>/` — plaintext `reports/raw/` gitignored, sops-encrypted archive committed when the repo uses sops (otherwise local-only), pack/restore with the skill's `scripts/archive-raw.sh` / `scripts/decrypt-raw.sh` | — | NixOS MCP (unstable) for NixOS fix verification |
| security patch / fix pass | the `security-patch` skill (`dendritic-modules/programs/agent-skills/security-patch/`, manually invoked only); takes a previous audit dir (`docs/security/<YYYY-MM-DD>/`) as starting context, runs the triage walkthrough if `triage.md` is missing, then plan → execute (one pass per jj change, human approval before every apply) → verify → close; templates in its `assets/` | — | NixOS MCP (unstable) for option verification |
| flake inputs / pinning | the "Flake inputs (tack)" section above | everything else | tack |

## Fleet inventory (`inventory/`, exposed as `flake.inventory`)

Stable, non-secret facts shared across NixOS hosts, k8s manifests and
Terranix: host metadata (systems, LAN/tailscale IPs, roles, tags), DNS
zones and per-service FQDNs, network CIDRs, Storage Box sub-accounts, and
the maintenance schedule. **No secrets, no provider-generated IDs, no
OpenTofu outputs** — those stay in sops and tofu state.

- NixOS modules: `self.inventory` (via the `self` specialArg).
- Terranix modules: `inventory` (via `extraArgs.inventory` in infra/default.nix).
- easykubenix modules: `inventory` (via `specialArgs.inventory` in flake.nix).

Remote builder definitions live in `inventory.builders`, using the same
data/schema/assertion triple as the other namespaces. Hosts opt in as consumers
by importing `self.nixosModules.remote-builders`; builder hosts also import
`self.nixosModules.nix-builder-server` to provision the builder user,
trusted-users and binfmt emulation. Consumers decrypt the shared private key
from `secrets/nix-builder.sops.yaml` to `/root/.ssh/nix-builder-key`; builder
hosts authorize the matching public key for `nix-builder`. Rotate the keypair
by updating the SOPS file and server module together.

Heavy/deferrable jobs (backups, dedup, mass IO) run inside
`inventory.maintenance.windows.nightly` (22:00–06:00) — either as a named
slot in `inventory.maintenance.slots` (planned, long-running, staggered)
or via `inventory.lib.systemd.windowTimer` for ad-hoc jobs. Never hardcode
schedules for such services; derive them with `inventory.lib`
(`slotTimer`, `slotCron`, `windowTimer`).

Validation lives in `inventory/` itself so every consumer (NixOS, Terranix,
Kubenix) sees it, merged by `inventory/default.nix` via `lib.evalModules`:

- `inventory/data/` — the pure data files, one per namespace (no lib, no
  logic).
- `inventory/modules/` — the schema: strict option types for every key in
  data/ (`modules/hosts.nix` declares `options.hosts`, ...). Undeclared
  keys are eval errors, so typos fail instead of being silently ignored;
  adding a new fact is always a schema + data change. Type errors fail
  fast, one at a time.
- `inventory/assertions/` — invariants as NixOS-style
  `{ assertion, message }` records, one module per data file
  (`assertions/hosts.nix` guards `data/hosts.nix`, ...; register new files
  in `assertions/default.nix`): IPv4/CIDR syntax, address uniqueness,
  host-IPs-inside-declared-networks, network/mask overlap with documented
  exceptions, fqdn/zone consistency, host↔service cross-references,
  maintenance-window and slot-staggering rules, storage account consistency
  — written with the pure helpers from `inventory/lib.nix` (`check`,
  `parseIPv4`, `parseCIDR`, `ipInCidr`, `cidrsOverlap`, `inWindow`,
  `dupEntries`, ...).

`inventory/default.nix` forces all assertion records and throws once,
listing every violation. Fix the data, never bypass an assertion.

## Flake inputs (tack)

Inputs are pinned in `.tack/pins.toml` — there is no `flake.lock`. **Never run
`nix flake update`.** Use `tack update` (needs `GH_TOKEN` from `gh auth login`).
Use `gh:owner/repo` shorthand and pin exact commits with `?rev=<sha>`.

Tuxedo builds a pinned upstream revision via `.tack/patches/nixpkgs/tuxedo-master.patch`.
Update its revision, source hash, and Cargo hash together, then run
`tack patch update nixpkgs` to regenerate the patched pin. Once the nixpkgs
release has the required features, run
`tack patch rm nixpkgs patches/nixpkgs/tuxedo-master.patch`.

`.tack/patches/nixpkgs/displaylink-fetch.patch` replaces DisplayLink's manual
store import with a hash-pinned Synaptics download. Refresh its URL and hash
together when nixpkgs bumps the driver. See README.md for the EULA and the
local-build cache warning.

## Common Workflows

- Test changes: `jj st && nixos-rebuild dry-build --flake .#<hostname>` (the
  `jj st` snapshots the working copy so new files are visible to the flake)
- Apply locally: `sudo nixos-rebuild switch --flake .#<hostname>`
- Deploy remote: `dply .#<hostname>`; rollback with
  `ssh <hostname> sudo nixos-rebuild switch --rollback`
- New secrets: edit the scope's `secrets.sops.yaml` with `sops`, reference via
  `config.sops.secrets.<NAME>.path`, refresh keys with `usops`
- Dev shell: `nix develop` (provides nixfmt, statix, sops, deploy-rs, `dply`,
  `evl`, `usops`)

## Task Workspaces (staged work)

For any task bigger than a trivial fix:

1. Create a jj workspace next to the main checkout:
   `jj workspace add ../nixos-<task>` (never inside it).
2. Copy the stage folders from `docs/_templates/task/` into the workspace.
3. Run stages in order (00-brainstorm, 01-plan, 02-implement, 03-verify).
   Each stage's CONTEXT.md names what to read, what to do, where to write
   `output.md`, and where to STOP for review. 00-brainstorm runs the EGM
   brainstorm skill (`/egm-brainstorm`) on the raw concept and produces
   `concepts_brief.md`; trivial fixes may skip it.
4. A stage is not done until the human approves its output.
5. When the task ships: write learnings back (repo facts here or in
   `docs/decisions/`; cross-project lessons to global memory), then
   `jj workspace forget <name>` and clean up.

Note for Mistral Vibe: a workspace outside the repo is outside the trusted
folder, so this AGENTS.md is not auto-loaded there. Run
`vibe --add-dir <main-checkout>` or read this file explicitly at stage 01.

## Module Pattern

Standard custom-module shape: `options.<path>` with `lib.mkOption` /
`lib.mkEnableOption`, then `config = lib.mkIf cfg.enable { ... }`. Add new
aspects as a `<name>.nix` flake-parts module under `dendritic-modules/` setting
`flake.nixosModules.<name>` (or `flake.homeModules.<name>`); import-tree picks
it up automatically — no registry to update. Multi-file bodies live in a
`_`-prefixed sibling directory (ignored by import-tree) referenced by the
aspect file. Hosts opt in by importing `self.nixosModules.<name>`.

Private submodules used by one dendritic module live in
`dendritic-modules/<name>/_modules/` and are imported explicitly by their
parent. `import-tree` ignores `/_` paths, so do not register these files as
independent flake modules.

Hosts opt into Tuxedo by importing `self.homeModules.tuxedo`. Configure it
through `programs.tuxedo.settings`: Home Manager links the generated TOML into
`$XDG_CONFIG_HOME/tuxedo/config.toml`, so in-app settings cannot be saved.
Back up or move an existing config before the first activation.

## Memory and Decisions

After a task ships, write durable lessons back. Rule of thumb: if the lesson
would still matter in a different project, it goes to global memory
(`~/.config/agents/memory/`); if it only matters here, it goes into this file
or a dated note in `docs/decisions/` — e.g. `docs/decisions/2026-12-stalwart-v1.md`,
recording *why* a change was made (create the folder with the first note).
Never write secrets, tokens, keys or private IPs to either location.
