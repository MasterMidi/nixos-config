{
  outputs =
    args:
    let
      inputs = args // ((import ./.tack) { overrides = args.tackOverrides or { }; });
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      debug = true;

      imports = [
        {
          # tack keeps pins outside flake.lock, so flake-parts' `self.inputs` is
          # inputs'.nixpkgs. Provide it from the tack-resolved nixpkgs pin.
          perSystem = { system, ... }: {
            _module.args.pkgs = inputs.nixpkgs.legacyPackages.${system};
          };
        }

        inputs.flake-parts.flakeModules.flakeModules
        inputs.flake-parts.flakeModules.modules
        inputs.home-manager.flakeModules.home-manager
        inputs.disko.flakeModules.default

        (inputs.import-tree ./dendritic-modules)

        ./shell.nix
        ./infra
        ./k8s
        ./inventory/default.nix

        ./hosts/meridian
        ./hosts/andromeda
        ./hosts/aether # Hetzner vps
        ./hosts/zenith
        ./hosts/callisto # Raspi 5
        ./hosts/hyperion
        ./hosts/voyager
        ./hosts/pyxis

        # ./hosts/eris # Raspi 3

      ];

      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
    };
}
