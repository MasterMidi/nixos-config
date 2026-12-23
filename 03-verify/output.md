# Stage 03 — Verify: inventory-driven remote builders

## Verdict

No new code blocker was found in the final diff. Activation is paused for two
explicit decisions: preserve meridian's existing manual builder key, and accept
that andromeda remains an unactivated builder during the meridian/zenith-only
test.

## Checks completed

- An independent read-only review confirmed the approved boundary: only
  zenith, andromeda, aether, meridian and hyperion received the consumer
  configuration; callisto, voyager and pyxis have no diff.
- Final dry-builds passed for all five affected configurations. Inventory
  assertions and focused evals passed for secret ownership/path/mode, SSH key
  paths, authorized keys, known-host pins and self-exclusion.
- Rendered `/etc/nix/machines` was checked on all five configurations. Zenith
  correctly advertises `x86_64-linux,aarch64-linux`; the consumer-side
  `system`-masks-`systems` issue is fixed.
- The encrypted private key derives the new authorized public key
  (`SHA256:VN0wp1GEV2dUGnH1C2s/XfL5OZon+I4lqZoDkcaAiyo`). SOPS reports the file
  encrypted, its recipients match the existing shared rule, and no plaintext
  OpenSSH private key remains in the repo.
- Meridian's SSH-host-derived age identity matches its existing shared-rule
  recipient, so the new secret should decrypt during activation.
- Eval attempts on untouched hosts exposed pre-existing failures also present
  at parent `cf50fab2`: the fzf/ncps assertions on callisto and a duplicate
  flake overlay on voyager. They are not caused by this diff and were not
  changed.

## Activation findings

1. **Meridian has an existing manual keypair.**
   `/root/.ssh/nix-builder-key` and `.pub` currently have fingerprint
   `SHA256:9tUPUovxSilhOTmyxdYu91dmLvCkBNZGj/GHDKPXDCM`.
   Activation will replace the private key with the shared SOPS key; the old
   `.pub` would be stale. Back up both files first, then regenerate the `.pub`
   from the activated private key.
2. **Andromeda is a phantom builder during this partial rollout.** Consumers
   will advertise it, but it will not be activated and will not accept the new
   key. Nix can silently fall back to local builds. The kill switch is removing
   `andromeda` from `inventory/data/builders.nix` until it is ready.
3. **Do the meridian and zenith steps close together.** Until zenith is
   deployed, meridian's new key will not be authorized there. A read-only check
   found no existing builder key or authorized-keys file on zenith to preserve.
4. Hyperion's existing SOPS recipient remains unverified because the host is
   offline. It is not being activated.
5. Deferred low-priority follow-ups: add a host-public-key format assertion,
   document host re-key/restore and shared-key rotation, and remove the
   pre-existing duplicate binfmt entry in `hosts/zenith/system.nix`.

## Proposed activation sequence — not run

Backup meridian's existing keypair:

```bash
backup=$(sudo mktemp -d /root/.ssh/nix-builder-backup.XXXXXXXX) &&
sudo cp -a /root/.ssh/nix-builder-key /root/.ssh/nix-builder-key.pub "$backup"/ &&
printf 'Backup: %s\n' "$backup"
```

Activate meridian and regenerate the public half from the new private key:

```bash
cd /etc/nixos && git add -A && sudo nixos-rebuild switch --flake .#meridian
sudo sh -c 'ssh-keygen -y -f /root/.ssh/nix-builder-key > /root/.ssh/nix-builder-key.pub && chmod 0644 /root/.ssh/nix-builder-key.pub'
sudo ssh-keygen -lf /root/.ssh/nix-builder-key
cat /etc/nix/machines
systemctl --failed
```

Deploy zenith (the exact command requiring separate approval):

```bash
cd /etc/nixos && git add -A && nixos-rebuild dry-build --flake .#zenith
dply --interactive .#zenith
```

After both activations, test only the approved path from meridian to zenith:

```bash
sudo nix store ping --store ssh-ng://nix-builder@zenith
nix build nixpkgs#hello
```

Do not test or activate andromeda, aether, hyperion, callisto or voyager under
the current boundary.

## Write-back proposals

- Keep the key location/rotation fact in `AGENTS.md`; consider a `decisions/`
  note for the shared-key blast radius, phantom-builder kill switch and host
  re-key/restore procedure.
- After the work ships, consider global memory notes for: emitting `systems`
  only in `nix.buildMachines` and verifying the rendered machines file; using
  `ssh-to-age` on public host keys for pre-activation SOPS recipient checks;
  and the colocated-jj/flake requirement to `git add -A` before Nix sees new
  files.

## Activation result

- Meridian's manual keypair was backed up to
  `/root/.ssh/nix-builder-backup.CUtRCJAG` with its original fingerprint
  verified. The approved switch then succeeded; the new generation is
  `/nix/store/xlwsiblp2ac8h5nhvxgxls1mblgw4qam-nixos-system-meridian-27.05.20261216.dirty`.
- Meridian's activated private/public fingerprints match the new shared key,
  the secret target is `0400 root:root`, rendered machines are correct, no
  units are failed, and Michael's personal key symlinks are unchanged.
- Zenith's fresh dry-build passed. `dply --interactive .#zenith` was confirmed
  for `[zenith.system]` but failed **before activation** while building
  `discord-canary-unwrapped-1.0.2553`: `tar: vk_swiftshader_icd.json: Cannot
  write: No space left on device`.
- The first GC without `-d` deleted 3,892 unreachable paths and freed 36.1 GiB;
  all system generations were preserved. The retry then failed **before
  activation** in `rust-rover-2026.3.2`, again with `No space left on device`.
- Zenith remains on
  `/nix/store/qy0zzqar4lxhiwjvd7zjfjqjv18yqiir-nixos-system-zenith-27.05.20261206.f13cc22`
  with no failed units. `/nix` is now 140 GiB with 129 GiB used and about
  3.8 GiB available (98%). A new dry-run without `-d` reports 15,929
  unreachable paths. No second GC has run.
- The pinned deploy-rs source confirms that `--remote-build` is a boolean flag
  that can only force remote building on; it cannot override the profile's
  `remoteBuild = true` back to false.
- No meridian→zenith ping or build test has run because zenith did not
  activate. No commit has been created.

## Revised plan requiring approval

1. Run `sudo nix-collect-garbage` on zenith again **without `-d`**, preserving
   every generation.
2. Build the finished zenith closure locally on meridian (129 GiB free) with
   `nix build --no-link .#nixosConfigurations.zenith.config.system.build.toplevel`.
3. Measure the missing runtime closure using `nix copy --dry-run` to zenith and
   stop for approval before activation; the exact size is not yet known.
4. Only after separate approval, use
   `sudo nixos-rebuild switch --flake .#zenith --target-host root@zenith`.
   The installed help confirms that this builds locally when `--build-host` is
   absent, avoiding another remote derivation-closure build. Run the approved
   meridian→zenith tests only if activation succeeds.

## Local-build measurement result

- The second GC without `-d` deleted 18,046 unreachable paths and freed
  40.3 GiB. Zenith has about 49 GiB free and all generations remain intact.
- The local build succeeded on meridian, producing
  `/nix/store/pcmrw5i6f69svhx0745ddvmf6mq1gyj6-nixos-system-zenith-27.05.20261216.dirty`.
  Meridian has about 91 GiB free afterward.
- `nix copy` does not support `--dry-run`; the probe failed before copying.
  A read-only batch existence check plus NAR metadata found 3,282 total paths
  (46.20 GiB), of which 3,184 paths are missing on zenith (45.30 GiB). This
  leaves only about 3.7 GiB nominal headroom; actual hardlink savings are
  uncertain. Largest missing paths include Rider, RustRover, Android Studio,
  hipBLASlt, OnlyOffice and QEMU.
- A fresh normal GC dry-run reports zero unreachable paths. The `-d` dry-run
  also reports zero additional store paths and proposes removing unrelated
  user-profile versions 10 and 11, so deleting generations is not a reliable
  way to create the required headroom.

## Zenith stopped; Andromeda evaluation

- The user directed that no further zenith activation attempts be made. No
  `--target-host` activation ran. Zenith remains on its old generation with
  about 49 GiB free after the second GC; its finished closure was built locally
  but not copied or activated.
- Read-only Andromeda checks found about 37 GiB free on its 119 GiB root
  filesystem, k3s active, no failed units, no existing builder key files, and
  generations 574–576. Its active generation is
  `/nix/store/qlmwmi6y39zcxvlqmb3x1hcfsrlwsbkz-nixos-system-andromeda-27.05.20261206.f13cc22`.
  Its SSH-derived age identity matches the existing SOPS recipient.
- Proposed next step, requiring approval: build Andromeda's finished closure
  locally on meridian with
  `nix build --no-link .#nixosConfigurations.andromeda.config.system.build.toplevel`
  and repeat the read-only missing-NAR measurement. Stop for size review before
  any activation.
- A later possible command is
  `sudo nixos-rebuild switch --flake .#andromeda --target-host root@andromeda`.
  This builds locally but bypasses deploy-rs magic rollback; any manual
  `ssh andromeda sudo nixos-rebuild switch --rollback` requires separate
  approval. Zenith would remain unupdated and advertised, so only the
  meridian→andromeda path would be tested.

## Stop

Wait for approval of the local Andromeda build/measurement or to pause. No
Andromeda change, activation or runtime test has run. Meridian remains
activated and healthy; its manual key backup is intact.
