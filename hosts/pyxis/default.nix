{
  inputs,
  self,
  ...
}:
{
  # Pyxis - the mariner's compass constellation - is a portable rescue
  # environment that only ever lives on a bootable USB stick. It is never
  # installed to a disk, has no deploy-rs node and holds no SOPS secrets
  # (a lost USB stick must not leak any).
  flake.nixosConfigurations.pyxis = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = {
      inherit inputs self;
    };
    modules = [
      # Upstream graphical installation media base: live squashfs, EFI and
      # USB bootable ISO, sshd, NetworkManager, X server, gparted, firefox,
      # memtest86+ in the boot menu. Its `mkImageMediaOverride` settings
      # enforce the ephemeral live filesystem layout, so this host can never
      # accidentally install itself anywhere.
      (
        { modulesPath, ... }:
        {
          imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-graphical-base.nix") ];
        }
      )

      ./configuration.nix
    ];
  };

  # Build the rescue ISO with: nix build .#pyxis-iso
  # This is the modern replacement for the archived nixos-generators
  # (`nixos-generate -f iso`); image building lives in nixpkgs now.
  perSystem =
    { ... }:
    {
      # NB: `self` is not a perSystem module argument; it is captured
      # from the enclosing flake scope above.
      packages.pyxis-iso = self.nixosConfigurations.pyxis.config.system.build.isoImage;
    };
}
