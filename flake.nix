{
  outputs =
    { self, ... }@args:
    let

      # so merge them over the tack-resolved pins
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
        ./inventory/default.nix

        ./modules/nixos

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

      perSystem =
        {
          system,
          pkgs,
          lib,
          ...
        }:
        let

          eknBuild = import inputs.easykubenix {
            inherit pkgs;
            specialArgs.inventory = self.inventory;
            modules = [
              ./k8s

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
