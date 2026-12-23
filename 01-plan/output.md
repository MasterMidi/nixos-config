# Stage 01 — Plan: inventory-driven remote builders

## Goal

Move builder definitions out of the `builder.*` flake-parts option into
`inventory.builders` (data + schema + assertions), and replace the single
`nixosModules.nix-builder` with two inventory-driven modules:

- `nixosModules.remote-builders` — consumer side: adds the fleet's builders
  as `nix.buildMachines` remotes + pins their host keys.
- `nixosModules.nix-builder-server` — builder side: provisions the
  `nix-builder` user, trusted-users and binfmt emulation, active only when
  the host itself is listed in `inventory.builders`.

## Decisions (made with the human during stage 01)

1. **Credentials**: move config with clearly-marked placeholder
   `hostPublicKey` values for both hosts; no key-format assertion; real host
   keys + the sops-provisioned client key are a deferred follow-up.
2. **Settings** (evaluated against facter reports in
   `dendritic-modules/facter/reports/`):
   - zenith (8-core AMD, B650E, ROCm/gaming workstation): unchanged —
     `maxJobs 8`, `speedFactor 3`, systems `x86_64-linux` + `aarch64-linux`
     (emulated), features `nixos-test benchmark big-parallel kvm`.
   - andromeda (6-core AMD, B450-F, 24 GiB, k3s server + media stack):
     `maxJobs 4`, `speedFactor 2`, systems `[ "x86_64-linux" ]` only,
     default features.
3. **Module shape**: split into the two modules above (not one combined
   module).
4. **From EGM brainstorm drilling** (stage 00): scope is config location
   only — real key provisioning stays a follow-up, and the dedicated
   builder keypair's private half will live in sops on consumer hosts so
   it never rotates. Silent fallback to local builds when a builder is
   unreachable is accepted. Load-based dynamic maxJobs is out of scope
   entirely. Host SSH keys double as sops age identities
   (`sops.age.sshKeyPaths`), so they are stable across reinstalls; the
   only residual coupling is that a deliberate host re-key requires
   updating the inventory `hostPublicKey` pin in the same change.

## Files

### New: `inventory/data/builders.nix`

Attr name = hostname = SSH target (same resolution behavior as today's
`hostName = "zenith"`).

```nix
{
  zenith = {
    system = "x86_64-linux";
    systems = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    maxJobs = 8;
    speedFactor = 3;
    supportedFeatures = [
      "nixos-test"
      "benchmark"
      "big-parallel"
      "kvm"
    ];
    # TODO placeholder — replace with zenith's real SSH host public key
    hostPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI...<zenith-host-key-here>";
  };
  andromeda = {
    system = "x86_64-linux";
    systems = [ "x86_64-linux" ];
    maxJobs = 4;
    speedFactor = 2;
    supportedFeatures = [
      "nixos-test"
      "benchmark"
      "big-parallel"
      "kvm"
    ];
    # TODO placeholder — replace with andromeda's real SSH host public key
    hostPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI...<andromeda-host-key-here>";
  };
}
```

### New: `inventory/modules/builders.nix` (schema, strict like the others)

`options.builders = attrsOf (submodule { ... })` with:

- `system`: enum `[ "x86_64-linux" "aarch64-linux" ]` (required)
- `systems`: listOf same enum, default `[ ]`
- `maxJobs`: int, default `1`
- `speedFactor`: int, default `1`
- `supportedFeatures`: listOf str, default `[ "nixos-test" "benchmark" "big-parallel" "kvm" ]`
- `hostPublicKey`: str (required)

### New: `inventory/assertions/builders.nix`

Using `lib.check` from `inventory/lib.nix`, mirroring `assertions/hosts.nix`:

- every key of `config.builders` exists in `config.hosts`
- `builders.<h>.system == hosts.<h>.system`
- `builders.<h>.system` is a member of `builders.<h>.systems`
- `maxJobs >= 1` and `speedFactor >= 1` for every builder
- deliberately **no** `hostPublicKey` format check (placeholders deferred)

### Modified: `inventory/data/default.nix`, `inventory/modules/default.nix`, `inventory/assertions/default.nix`

Register `builders.nix` (data: `builders = import ./builders.nix;`;
modules/assertions: add to `imports`).

### Delete: `dendritic-modules/options/flake-parts/nix-builder.nix`

The flake-parts wrapper (`options.builder`, `flake.builders`) is no longer
needed once data lives in inventory.

### New: `dendritic-modules/remote-builders.nix`

Plain aspect file (pattern of `dendritic-modules/nix.nix`) setting
`flake.nixosModules.remote-builders`. Body, given `{ self, config, lib, ... }`:

- `nix.distributedBuilds = true`
- `nix.buildMachines`: `self.inventory.builders` minus the host itself,
  mapped to `{ hostName = <attr name>; system; systems; maxJobs; speedFactor;
  supportedFeatures; protocol = "ssh-ng"; sshUser = "nix-builder";
  sshKey = "/root/.ssh/nix-builder-key"; }` (mechanism constants stay in the
  module, exactly as today)
- `programs.ssh.knownHosts`: `mapAttrs (_: b: { publicKey = b.hostPublicKey; })`
  over `self.inventory.builders`

### New: `dendritic-modules/nix-builder-server.nix`

Sets `flake.nixosModules.nix-builder-server`. Body:

- `me = self.inventory.builders.${config.networking.hostName} or null`,
  `isBuilder = me != null`
- `users.users.nix-builder` (mkIf isBuilder) with the existing hardcoded
  authorized key `ssh-ed25519 …vfY nix-remote-builder`
- `nix.settings.trusted-users = mkIf isBuilder [ "nix-builder" ]`
- `boot.binfmt.emulatedSystems = mkIf isBuilder (filter (s: s != me.system) me.systems)`

### Modified: `hosts/zenith/default.nix`

- remove the `builder.zenith = { … };` block
- imports: replace `self.nixosModules.nix-builder` with
  `self.nixosModules.remote-builders` + `self.nixosModules.nix-builder-server`

### Modified: `hosts/andromeda/default.nix`

- imports: replace `self.nixosModules.nix-builder` with both new modules
  (andromeda becomes a builder as well as a consumer)

### Modified: `AGENTS.md` (and `README.md` if it mentions builders)

- inventory section: document the new `builders` attr (data/modules/
  assertions triple, like the other namespaces)
- note the two modules and that any host can opt in as a consumer by
  importing `nixosModules.remote-builders`
- optionally a short `decisions/` note recording *why* credentials are
  placeholders (deferred provisioning) — folder to be created with the
  first note

## Out of scope

- deploy-rs `remoteBuild` flags (separate mechanism) — untouched.
- Real SSH host keys and the sops client key — deferred follow-up.
- Other hosts opting in as consumers — possible anytime now, not done here.

## Risks

- Placeholder `hostPublicKey` values produce invalid `knownHosts` pins, so
  real remote builds will not authenticate until the follow-up lands.
  Accepted knowingly.
- SSH target resolution: attr names (`zenith`, `andromeda`) must resolve on
  consumers. Unchanged for zenith; andromeda-as-target is new (it imports
  the avahi module) — verify manually after deploy.
- Inventory eval is strict: schema and data land in the same change, so no
  intermediate broken state.
- Load on andromeda (4 jobs on a k3s server) — accepted by the human.

## Verification (stage 02 dry-build, stage 03 review)

- Repo critical rule #3 (project AGENTS.md, which overrides the jj-only
  user rule for this command):
  `git add -A && nixos-rebuild dry-build --flake .#zenith` and
  `git add -A && nixos-rebuild dry-build --flake .#andromeda`.
- `nix eval .#inventory.builders --json` — inspect merged data, forces the
  assertion set.
- `nix eval .#nixosConfigurations.zenith.config.nix.buildMachines --json`
  and the andromeda equivalent — confirm each excludes itself and includes
  the other builder with the expected maxJobs/systems.
- Manual, after deploy and once real keys exist: a test build via
  `ssh-ng://nix-builder@zenith` from a consumer.

## Deferred follow-ups (not part of this task)

1. Replace both placeholder `hostPublicKey` values with the real SSH host
   public keys, then add a key-format assertion in
   `inventory/assertions/builders.nix`.
2. Provision the dedicated builder keypair's private half
   (`/root/.ssh/nix-builder-key`) via sops on consumer hosts — the keypair
   is unique to this purpose and sops-managed, so it never rotates; the
   public half is already hardcoded in the server module.
