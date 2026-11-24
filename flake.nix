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

  inputs = {
    # packages
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/=3.11.2"; # Deploy-rs is still broken for me with version nix version 2.32. This is latest determinate nix with version 2.31

    # All vscode extensions
    nix-vscode-extensions = {
      url = "github:nix-community/nix-vscode-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";

    # Core Flake Libraries
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";

    # nix/flake utilities
    devshell = {
      url = "github:numtide/devshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Home Manager
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Development tools
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # modules
    nixos-hardware.url = "github:NixOS/nixos-hardware/master"; # Hardware specific setup modules
    srvos = {
      url = "github:nix-community/srvos";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      # Declarative disk configuration
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-gaming.url = "github:fufexan/nix-gaming";
    gaze = {
      url = "github:GunduLabs/gaze";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # deployment & secret tools
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    deploy-rs = {
      url = "github:serokell/deploy-rs/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kubenix = {
      url = "github:hall/kubenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    easykubenix = {
      url = "github:lillecarl/easykubenix/92d767564608bdbd43fe0ab3a8f8f88d8406cbe0";
      flake = false;
    };
    terranix = {
      url = "github:terranix/terranix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Theming and customization
    nix-colors.url = "github:misterio77/nix-colors"; # Theming in nix configuration
    betterfox = {
      url = "github:yokoffing/Betterfox"; # Firefox settings
      flake = false;
    };
    firefox-gnome-theme = {
      url = "github:rafaelmardojai/firefox-gnome-theme";
      flake = false;
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      debug = true; # needed for nixd options evaluation

      imports = [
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
