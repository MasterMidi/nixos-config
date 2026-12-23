# Stage 02 — Implement: inventory-driven remote builders

## Changes

- Rebased the `nixos-inventory-builders` workspace onto `q` (`feat(agents): add opencode-vibe-agent provider`).
- Added `inventory.builders` as a data/schema/assertion triple for zenith and andromeda.
- Replaced zenith's `hostPublicKey` placeholder with its existing ed25519 host key, verified against `/etc/ssh/ssh_host_ed25519_key.pub` and `ssh-keyscan`; no new key was generated.
- Replaced the combined `nixosModules.nix-builder` flake-parts wrapper with:
  - `nixosModules.remote-builders` for consumer build machines and known-host pins.
  - `nixosModules.nix-builder-server` for the builder user, trusted-users and binfmt emulation.
- Updated zenith and andromeda to import both new modules; removed the old `builder.zenith` block.
- Documented the inventory namespace and module opt-in in `AGENTS.md`. README.md had no builder references.

## Verification

- Formatted all changed Nix files with the dev shell's `nixfmt`.
- `git add -A && nixos-rebuild dry-build --flake .#zenith` — passed. Only pre-existing rename/deprecation warnings appeared.
- `git add -A && nixos-rebuild dry-build --flake .#andromeda` — passed.
- `nix eval .#inventory.builders --json` — passed, forcing the inventory assertion set.
- Evaluated `programs.ssh.knownHosts.zenith.publicKey` on both hosts; both match the inventory value and the key presented by `ssh-keyscan`.
- `nix eval .#nixosConfigurations.zenith.config.nix.buildMachines --json` — contains only andromeda, with maxJobs 4, speedFactor 2 and x86_64-linux.
- `nix eval .#nixosConfigurations.andromeda.config.nix.buildMachines --json` — contains only zenith, with maxJobs 8, speedFactor 3 and x86_64-linux plus aarch64-linux.

## Follow-up — shared builder credentials

- Moved the `nixos-inventory-builders` change into the default workspace and
  removed the old workspace after verifying an identical diff hash.
- Generated a dedicated ED25519 keypair (fingerprint
  `SHA256:VN0wp1GEV2dUGnH1C2s/XfL5OZon+I4lqZoDkcaAiyo`). Its private half is
  encrypted in `secrets/nix-builder.sops.yaml` under the existing shared rule.
- `remote-builders` now installs the private key as root-owned
  `/root/.ssh/nix-builder-key` with mode `0400` and uses that secret path for
  every build machine. `nix-builder-server` authorizes only the new public key;
  the old key was removed.
- Added `aether`, `meridian` and `hyperion` as consumers. `callisto`, `voyager`
  and `pyxis` remain unchanged: the Pi hosts still need SOPS identities and
  verified network reachability, and pyxis is an ephemeral ISO. Hyperion was
  offline, so its existing SOPS recipient was not live-verified.
- Replaced andromeda's placeholder with its verified ED25519 host public key.
- Removed the consumer-side `system` assignment after rendered-file evaluation
  showed that it masked `systems`; Zenith now renders as
  `x86_64-linux,aarch64-linux`.

### Follow-up verification

- Formatted changed Nix files with the dev shell's `nixfmt`.
- Final `git add -A && nixos-rebuild dry-build --flake .#<host>` passed for
  zenith, andromeda, aether, meridian and hyperion.
- `nix eval .#inventory.builders --json` passed, forcing inventory assertions.
- Evaluated all five configurations: the secret path, root ownership and mode;
  build-machine SSH paths; both real known-host pins; and builder-only
  authorization of the new public key all match the intended configuration.
- Rendered `/etc/nix/machines` on all five configurations: each host excludes
  itself and Zenith advertises both approved systems.
- `sops filestatus` reports encrypted; its recipient set matches the existing
  shared-rule secret. A local decrypt-to-temp check derived the authorized
  public key, and the plaintext temp key was deleted. No plaintext OpenSSH
  private key or old authorized key remains in active repo files.
- No switch, deploy, commit, runtime SSH test or stage-03 review was performed.

## Stop

Wait for human review of the diff before stage 03 runs.
