# Stage 01 — Plan

## Read first

- Main `AGENTS.md` (routing table, inventory section, module pattern)
- `inventory/default.nix`, `inventory/data/hosts.nix`,
  `inventory/modules/hosts.nix`, `inventory/assertions/hosts.nix`,
  `inventory/lib.nix` (patterns for the new builders namespace)
- `dendritic-modules/options/flake-parts/nix-builder.nix` (current builder
  module being replaced)
- `hosts/zenith/default.nix`, `hosts/andromeda/default.nix` (current
  imports + `builder.zenith` block)
- `dendritic-modules/facter/reports/{zenith,andromeda}-facter.json`
  (hardware for settings evaluation)

## Do

Produce a short implementation plan: files to change, modules/options to
use (verify every name with the NixOS MCP server, channel "unstable"),
risks, and how stage 03 will verify the result.

## Write to

output.md

## Stop

Wait for human approval of the plan before stage 02 runs.
