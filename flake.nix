{
  description = "A dendritic NixOS configuration for all my machines.";

  nixConfig = {
    allowUnfree = true;
    extra-substituters = [
      "https://nixos-raspberrypi.cachix.org"
      "https://install.determinate.systems" # determinate nix
    ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
      "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM=" # determinate nix
    ];
  };

  outputs =
    { self, ... }@args:
    let
      # flake-parts needs the flake output arguments (incl. self) as `inputs`,
      # so merge them over the tack-resolved pins
      inputs = args // ((import ./.tack) { overrides = args.tackOverrides or { }; });
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      debug = true; # needed for nixd options evaluation

      imports = [
        {
          # tack keeps pins outside flake.lock, so flake-parts' `self.inputs` is
          # empty and it cannot derive perSystem's default `pkgs` from
          # inputs'.nixpkgs. Provide it from the tack-resolved nixpkgs pin.
          perSystem = { system, ... }: {
            _module.args.pkgs = inputs.nixpkgs.legacyPackages.${system};
          };
        }

        # Enable builtin and external modules
        inputs.flake-parts.flakeModules.flakeModules
        inputs.flake-parts.flakeModules.modules
        inputs.home-manager.flakeModules.home-manager
        inputs.disko.flakeModules.default

        (inputs.import-tree ./dendritic-modules)

        ./shell.nix
        ./infra

        ./modules/nixos
        # ./modules/flakes

        ./hosts/meridian # Laptop
        ./hosts/andromeda # Nas / Server
        ./hosts/aether # Hetzner vps
        ./hosts/zenith # Workstation
        ./hosts/callisto # Raspi 5
        ./hosts/hyperion # wsl work laptop
        ./hosts/voyager
        ./hosts/pyxis # live USB rescue stick

        # ./hosts/eris # Raspi 3
        # ./hosts/polaris # Old asus laptop
        # ./hosts/altair # spare server
      ];

      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      perSystem =
        {
          system,
          pkgs,
          lib,
          ...
        }:
        let
          # 1. Instantiate easykubenix with your configuration
          eknBuild = import inputs.easykubenix {
            inherit pkgs;
            modules = [
              ./k8s
              # You can add more modules here
            ];
          };
          validateScript = pkgs.writeShellScriptBin "validate" ''
            exec ${lib.getExe eknBuild.validationScript} "$@"
          '';
          deployScript = pkgs.writeShellScriptBin "deploy-safe" ''
            set -e # Exit immediately if validation fails

            echo "🔍 Starting Pre-flight Validation..."
            ${lib.getExe eknBuild.validationScript}

            echo "✅ Validation successful!"
            echo "🚀 Starting Deployment..."
            exec ${lib.getExe eknBuild.deploymentScript} "$@"
          '';
        in
        {
          packages.openthread-border-router = pkgs.callPackage ./pkgs/openthread-border-router { };

          packages.k8s-manifests = eknBuild.manifestYAMLFile;

          apps.validate = {
            type = "app";
            program = lib.getExe validateScript;
          };

          apps.deploy = {
            type = "app";
            program = lib.getExe deployScript;
          };
        };

      flake.overlays.default = final: prev: {
        openthread-border-router = prev.callPackage ./pkgs/openthread-border-router { };
      };
    };
}
