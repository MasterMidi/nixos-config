# Pyxis

The mariner's compass constellation. A **live USB rescue stick**: boots into a
light Xfce desktop (autologin as `nixos`, passwordless sudo) stuffed with disk,
filesystem, data-recovery and network tools for repairing other machines.

There is **no password**: the `nixos` account has an empty one. At the
LightDM greeter after a logout, select `nixos` and just press Enter.
If the GUI ever wedges, virtual consoles (Ctrl+Alt+F2–F6) auto-login as
`nixos` too — from there `sudo systemctl restart display-manager` reboots
the GUI, or `passwd` sets a password you can use at the greeter.

Pyxis is never installed anywhere — it exists only as a bootable ISO written to
a USB stick. It has no deploy-rs node and no SOPS secrets on purpose: a lost
USB stick must not leak anything.

## Build the ISO

```console
$ nix build .#pyxis-iso
# result/iso/nixos-pyxis-*-x86_64-linux.iso
```

(Equivalent long form: `nix build .#nixosConfigurations.pyxis.config.system.build.isoImage`.
This uses nixpkgs' native ISO image building — `nixos-generators` is archived
and deprecated as of 2026, replaced upstream by `system.build.isoImage` and
`nixos-rebuild build-image`.)

## Write to a USB stick

```console
$ lsblk                                     # find the stick, e.g. /dev/sdX
$ sudo umount /dev/sdX*
$ sudo dd bs=4M conv=fsync oflag=direct status=progress \
    if=result/iso/nixos-pyxis-*.iso of=/dev/sdX
```

The ISO is both EFI and BIOS/USB bootable. The boot menu also offers memtest86+.

## Remote rescue

sshd is enabled on the stick. Michael's workstation SSH key is authorized for
both `nixos` and `root`, so after booting a headless machine you can SSH in
directly (`ssh root@<ip>`). For machines on the tailnet, or over the internet:
`sudo tailscale up` and then SSH to the machine's tailnet identity.

## Verify changes

```console
$ git add -A && nixos-rebuild dry-build --flake .#pyxis
```
