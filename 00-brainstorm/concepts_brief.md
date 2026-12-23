# Inventory-Driven Remote Builders for the NixOS Fleet

* **Author:** Michael Andreas Graversen
* **Date:** 2026-12-21

## Overview

The fleet's Nix remote-build settings currently live in a flake-parts option
defined inside one host's file (`hosts/zenith/default.nix`), with a single
generated module imported by two hosts. Only zenith is defined as a builder,
and the SSH credentials are placeholders, so remote builds have never
actually worked. The concept moves the builder definitions into the fleet
inventory as a new `builders` namespace (data + strict schema + assertions,
the same triple as the other inventory namespaces), lists zenith and
andromeda as the two builders, and replaces the single module with two plain
aspect modules: `remote-builders` (a host imports it to use the fleet's
builders as remote build machines) and `nix-builder-server` (a listed host
provisions the builder user, trusted-users and binfmt emulation). Scope is
deliberately limited to where the config lives; real key provisioning is a
follow-up.

Seven independent reviewers (Goldfish lenses) stress-tested the concept
against the actual repo and the pinned nixpkgs. The mechanical refactor is
sound, but the review found one verified rendering bug in the current
design, several places where the inventory would claim things the hosts do
not actually do (with failures that stay silent), a data-model problem with
how build speed is expressed, and one place where the concept's own
justification was factually wrong.

## Analysis

### 1. Blocker: the rendered machines file silently drops advertised systems

Raised by the design critic, verified against the pinned nixpkgs source
(`nixos/modules/config/nix-remote-build.nix`) and a live eval of andromeda's
current production config. When a `buildMachines` entry sets both `system`
and `systems`, the rendering gives `system` precedence and discards
`systems` entirely. The current module — and the plan — sets both, so
zenith's advertised emulated `aarch64-linux` never reaches
`/etc/nix/machines` today; andromeda's live config renders
`x86_64-linux` only. Meanwhile the server side configures binfmt emulation
for aarch64 that no consumer can ever be routed to. The plan's verification
step (evaluating the `nix.buildMachines` option) cannot detect this, because
both fields are visible in the option value; only
`config.environment.etc."nix/machines".text` shows the rendering. The
planned assertion "`system` is a member of `systems`" is irrelevant to
rendering and manufactures false confidence. Fix on the table: emit
`systems` only and leave `system` null in the consumer module, then verify
via the rendered machines file plus one real aarch64 test build.

### 2. Blocker cluster: the inventory would claim things hosts do not do, and every failure is silent

Raised by six of seven lenses (inventive catalyst, structural, naive reader,
codebase auditor, design critic, tech lead). Two gaps:

- **Phantom builders.** Consumer behavior is driven purely by inventory
  data, but server activation requires the host file to import
  `nixosModules.nix-builder-server`. Nothing asserts the two agree. A host
  listed in `builders` without the import is advertised to every consumer,
  accepts no builds, and — because silent local fallback is accepted —
  the failure is invisible forever. Today the definition and the import are
  co-located in the same host file; the refactor deliberately separates
  them.
- **Identity by convention.** Three names must coincide — inventory attr
  name, `networking.hostName`, and the SSH-resolvable target — and nothing
  asserts it (inventory eval cannot see host config). They match today on
  both hosts, but the repo already documents that names diverge
  (`deploy.hostname` is "not DNS truth"). The old schema had an explicit
  `hostName` field; the new one drops it, removing the escape hatch.

Fixes on the table: derive the server import from inventory membership;
add stage-03 eval checks per builder host (`users.users.nix-builder`
presence, rendered machines file); keep an explicit `sshTarget` field or
derive the target from the inventory's existing `lanIPv4`/`tailscaleIPv4`
data; document the naming invariant in AGENTS.md.

### 3. Major: placeholder credentials poison the fleet-wide ssh known_hosts and tax every build

Raised by six lenses. `programs.ssh.knownHosts` writes
`/etc/ssh/ssh_known_hosts`, which applies to *all* SSH from a host —
deploy-rs, `dply`, admin ssh — not just nix. The placeholder strings are
malformed base64, so from the first deploy every consumer carries broken
pins; per-derivation SSH attempts with `connect-timeout = 5` stall
interactive builds until the follow-up lands; and perpetual placeholder
noise masks the host-key-mismatch signal that would otherwise reveal a real
key change or a MITM. Each host also pins its own key (pure noise). The
repo's own history is evidence that "deferred follow-up" has no forcing
function here: the identical placeholder has already persisted in
`hosts/zenith/default.nix`. Fixes on the table: type `hostPublicKey` as
`nullOr str` and emit pins only when set; gate `distributedBuilds` and the
pins on a provisioned flag; a format assertion (but that blocks the
incremental scope the author wants); sequence real keys first, config move
second.

### 4. Major: the speedFactor data model is semantically wrong for a heterogeneous fleet

Raised by the codebase auditor (blocker), design critic, zoom-out and
inventive catalyst. Nix treats `speedFactor` as the builder's speed
*relative to the consuming machine* (local is implicitly 1). One absolute
value per builder is only correct if all consumers are identical machines.
Concretely: zenith (8 cores) would see andromeda (6 cores, k3s server)
advertised at factor 2 and prefer offloading to it over building locally —
shipping work from the faster machine to the slower one. The local machine
cannot be assigned a speedFactor (open upstream issue), so remotes may be
preferred over local builds; this could not be verified on the pinned nix
and needs one instrumented real build once keys exist. Related: a single
entry cannot price per-system capacity, so zenith's qemu-emulated aarch64
(roughly 10–50x slower than native) is advertised at the same factor 3 as
its native x86 path, while the fleet's *native* aarch64 hardware (callisto
Pi 5, voyager Pi 3) is not enrolled as builders at all. Fixes on the table:
per-consumer factors, restricting which hosts consume which builders,
factors set relative to the slowest consumer with the convention
documented, separate buildMachines entries per (host, system) pair, or not
importing `remote-builders` on zenith at all.

### 5. Major: duplicated facts patched with assertions instead of eliminated

Raised by zoom-out, inventive catalyst, structural, tech lead.
`builders.<h>.system` duplicates `hosts.<h>.system`, and the plan then
writes an assertion to police the duplication — deriving it from
`config.hosts` removes both the field and the assertion.
`supportedFeatures` duplicates the fleet-wide `nix.settings.system-features`
in `dendritic-modules/nix.nix`, which inventory-level assertions cannot
see; a host-side assertion inside the server module could compare the two.
The system enum is hardcoded in three places. The schema default
`systems = [ ]` is a state that always fails the membership assertion.
`hosts/zenith/system.nix:60` hardcodes `boot.binfmt.emulatedSystems` that
the new server module would also set — the plan's file list never touches
`system.nix`, so the exact fact this refactor centralizes stays duplicated.
`inventory/data/hosts.nix` tags zenith `"builder"`, a second indicator that
will drift from `builders` membership (andromeda becomes a builder with no
tag update planned). Concrete defect: andromeda would advertise `kvm`, but
nothing in `hosts/andromeda/` enables KVM — consumers would ship
kvm-requiring derivations (nixos-tests) to a machine that may not provide
them. The plan also contradicts itself: the decisions section says
andromeda gets "default features" while the data snippet lists all four
explicitly.

### 6. Major: one shared keypair fleet-wide, hardcoded in module code

Raised by six lenses. The server module hardcodes the authorized public
key; the private half goes via sops to every consumer. `trusted-users`
grants arbitrary derivation execution on every builder, so compromise of
any single consumer yields builder access on zenith *and* andromeda, and
revocation means fleet-wide rotation. "Never rotates" (the author's
decision) is a lock-in, not a feature: rotation requires editing the module
and re-provisioning every consumer's sops in lockstep. The hardcoded
pubkey also contradicts the refactor's own principle — fleet data moves to
inventory, but this fleet credential stays in module code. The current
location of the matching private key is unknown; if it is lost, the
hardcoded pubkey is unrecoverable without a repo edit. Fixes on the table:
per-consumer keypairs recorded as inventory data; at minimum move the
pubkey into inventory so rotation is a data edit; write the blast radius
and rotation runbook into the decisions note; harden the `nix-builder` user
(locked system user, forced command instead of `isNormalUser`).

### 7. Major: the "host keys are stable across reinstalls" rationale is backwards

Raised by structural, inventive catalyst, codebase auditor and tech lead —
and it corrects a claim made during drilling. The concept justified pin
stability by noting the host SSH key doubles as a sops age identity
(`sops.age.sshKeyPaths`). The reviewers checked the repo: that setting
*consumes* `/etc/ssh/ssh_host_ed25519_key` as an identity; nothing in the
repo backs up, persists or restores the host key (no impermanence/persist
mechanism exists in either host's config). Using the key as a sops identity
makes host-key loss *more* costly, not less. A reinstall that regenerates
the key produces three failures at once: sops decryption breakage on that
host, a stale `hostPublicKey` pin in inventory, and knownHosts mismatches
breaking all ssh to that builder. Fixes on the table: document and verify
the reinstall/restore procedure before relying on stability; provision the
host key itself from sops so pin and machine key share one source; add a
check comparing the inventory pin against the live key.

### 8. Major: this is a behavior change, not only a config move

Raised by codebase auditor and tech lead. Today zenith's `buildMachines` is
empty (the only builder is itself, filtered out). After the change zenith
consumes andromeda, so build load can flow from the faster workstation to
the slower k3s/Longhorn/media/ncps server, decided per-derivation by the
scheduler — not by anything in this config. Both hosts also have deploy-rs
`remoteBuild = true`, so deploying either host can now depend on the other
being up and reachable, and andromeda has magicRollback armed. The plan's
"out of scope: deploy-rs flags untouched" misses that the *interaction*
changes even though the flags don't. Fixes on the table: call it out as an
intentional behavior change with a recorded kill switch (drop andromeda
from `inventory/data/builders.nix`), or stage the rollout — land the
inventory move with only zenith listed, add andromeda in a second change.

### 9. Major: no way to notice any of this when it breaks

Raised by the codebase auditor. At least five distinct failure modes —
placeholder pin, missing client key, builder host asleep (zenith is a
desktop), bare-name resolution failure, host-key drift — all collapse into
the same silent local fallback, indistinguishable from "building locally,
quickly" in every observable. The fleet already runs Uptime Kuma and
gotify on andromeda; a systemd timer on consumers running
`nix store ping --store ssh-ng://nix-builder@<builder>` with alerting on
failure is nearly free and closes the triage gap. Not yet accepted by the
author. Related: builder-side build logs live only in the builder's
journald; the triage path from a consumer is unstated.

### 10. Minor cluster

- Andromeda's memory budget is unexamined: `maxJobs` counts jobs, not
  memory; `big-parallel`/`nixos-test` jobs can OOM a 24 GiB node running
  k3s and Longhorn; `OOMScoreAdjust` protects the daemon, not k3s. The
  oversubscription arithmetic (local `max-jobs = "auto"` plus the sum of
  remote maxJobs) is accepted but recorded nowhere.
- knownHosts pins are keyed by bare attr name, so connecting via IP or FQDN
  bypasses the pin; the pinned nixpkgs has a `publicHostKey` buildMachines
  field rendered into the machines entry itself — an alternative to
  knownHosts pinning worth evaluating.
- An inventory assertion failure throws fleet-wide, including the Terranix
  and easykubenix evals — consistent with existing strictness, but
  verification should eval-diff all 8 hosts plus infra and k8s outputs, not
  just the two builder hosts.
- `README.md` does not mention builders, so that plan item is vacuous;
  only AGENTS.md needs the new namespace documented.
- Creating a `decisions/` folder for one note invents a convention; an
  AGENTS.md line may suffice, and the repo root has a `todo.txt` for
  tracked follow-ups.
- Terminology: `system` vs `systems` is easy to swap; old and new module
  names differ by one suffix and grep matches both.
- `nix.distributedBuilds = true` is set unconditionally even when the
  filtered buildMachines list is empty.

### Verified sound (checked by reviewers, no action needed)

Deleting the flake-parts wrapper breaks nothing — no other consumer of
`config.builder` / `flake.builders` / `self.builders` exists outside the
three files being changed. `import-tree` auto-picks-up the two new aspect
files and the deletion, so no import-list edits are needed. The
`trusted-users` list merge with `dendritic-modules/nix.nix`'s
`[ "root" "@wheel" ]` concatenates correctly. The `mkIf`/`or null` pattern
is null-safe. Rollback is a single-commit revert with no persistent-state
migration. Data + schema + assertions landing in one change avoids
intermediate eval-broken states. Hostnames match inventory keys on both
hosts today, and andromeda's bare name already resolves fleet-wide (ncps
uses `http://andromeda:8501`).

## Goals vs. Non-Goals

* **In-Scope Goals:** move builder definitions into `inventory.builders`
  with the data/schema/assertions triple; configure zenith (maxJobs 8,
  speedFactor 3, x86_64-linux + aarch64-linux) and andromeda (maxJobs 4,
  speedFactor 2, x86_64-linux only) as builders; replace the flake-parts
  wrapper with two modules, `remote-builders` (consumer) and
  `nix-builder-server` (builder side); update the two host files; document
  the namespace in AGENTS.md.
* **Out-of-Scope Non-Goals:** real SSH key provisioning (deferred
  follow-up; the dedicated keypair's private half will live in sops on
  consumers); load-based dynamic maxJobs (rejected by the author);
  monitoring/alerting for builder reachability (raised by reviewers, not
  accepted); per-consumer keypairs (raised, not decided); enrolling
  callisto/voyager as native aarch64 builders; deploy-rs `remoteBuild`
  flag changes.

## Alternatives Weighed

- **Keep the existing flake-parts mechanism and just add
  `builder.andromeda`** (~15 lines, delivers the only new capability) —
  raised by the zoom-out lens; the refactor's payoff is config
  centralization, not capability. Not yet accepted or rejected by the
  author.
- **One combined module instead of two** — Rejected by author: the split
  was chosen for explicit per-role opt-in.
- **Dynamic load-based maxJobs / builder-side CPUWeight controls** —
  Rejected by author: "ignore all the dynamic maxjobs… I'll see if it ever
  becomes a problem I should address."
- **Key provisioning inside this task** — Rejected by author: "just the
  location and spread of the config for now."
- **Placeholder `hostPublicKey` strings that type-check as valid values** —
  chosen by the author earlier; contested by five lenses (silent failure,
  poisons known_hosts); open.
- **Emit `systems` only (leave `system` null) in buildMachines** — raised
  by the design critic with verified evidence against the pinned nixpkgs;
  open.
- **Derive the SSH target from inventory `lanIPv4`/`tailscaleIPv4`** —
  raised by multiple lenses; open.
- **Derive the server-module import from inventory membership** — raised by
  the inventive catalyst and structural lenses; open.
- **Per-consumer keypairs as inventory data** — raised by several lenses;
  open.
- **Staged rollout (zenith-only first, andromeda in a second change)** —
  raised by the tech lead; open.
- **`nullOr str` hostPublicKey with pins emitted only when set** — raised
  by the tech lead and naive reader; open.

## Key Decisions & Staging for Next Steps

Confirmed by the author during drilling:

1. Scope is config location only; real key provisioning is a follow-up.
2. The builder keypair is dedicated to this purpose; its private half will
   live in sops on consumer hosts so it never rotates.
3. Two modules (consumer / builder side), not one combined module.
4. Settings: zenith unchanged (8 jobs, factor 3, x86_64 + emulated
   aarch64); andromeda 4 jobs, factor 2, x86_64 only.
5. Silent fallback to local builds when a builder is unreachable is
   accepted.
6. Load-based dynamic maxJobs is out of scope entirely.

Open objections requiring an author decision before the stage-01 plan is
finalized, ordered by severity:

1. The `system`/`systems` rendering bug — emit `systems` only, verify via
   the rendered machines file (verified evidence, finding 1).
2. Placeholder pins in the fleet-wide known_hosts — `nullOr` + conditional
   pins, a provisioned flag, or keys-first sequencing (finding 3).
3. speedFactor semantics — per-consumer values, a documented convention,
   or an instrumented real build before trusting the numbers (finding 4).
4. The phantom-builder gap — stage-03 eval checks, inventory-derived
   imports, or a documented contract (finding 2).
5. The shared keypair's blast radius — document it, or move to
   per-consumer keys (finding 6).
6. The binfmt duplication in `hosts/zenith/system.nix` — delete the
   hardcoded line in the same change (finding 5).
7. The zenith→andromeda behavior change — accept it explicitly with a
   recorded kill switch, or stage the rollout (finding 8).
8. The host-key reinstall story — the stability claim made during drilling
   was wrong; document the actual restore procedure (finding 7).

Next step: the author reviews this brief and decides the open items; the
stage-01 plan is then updated to match and re-presented for approval before
implementation begins.
