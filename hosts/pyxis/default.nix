{
  inputs,
  self,
  ...
}:
{

  # installed to a disk, has no deploy-rs node and holds no SOPS secrets

  flake.nixosConfigurations.pyxis = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = {
      inherit inputs self;
    };
    modules = [
      # Upstream graphical installation media base: live squashfs, EFI and

      (
        { modulesPath, ... }:
        {
          imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-graphical-base.nix") ];
        }
      )

      ./configuration.nix
    ];
  };

  # (`nixos-generate -f iso`); image building lives in nixpkgs now.
  perSystem =
    { ... }:
    {

      packages.pyxis-iso = self.nixosConfigurations.pyxis.config.system.build.isoImage;
    };
}
