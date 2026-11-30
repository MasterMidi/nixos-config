{ self, ... }:
{
  flake.nixosModules.nix =
    {
      lib,
      inputs,
      config,
      ...
    }:
    {
      imports = [
        inputs.determinate.nixosModules.default
        inputs.ncro.nixosModules.ncro
      ];

      documentation = {
        enable = true;
        doc.enable = false;
        man.enable = true;
        dev.enable = false;
      };

      # Cleanup and nix build cli
      programs.nh = {
        enable = true;
        flake = "/etc/nixos"; # TODO: Derive from somewhere else, and define system wide
        clean = {
          enable = true;
          dates = "weekly";
          extraArgs = "--keep-since 4d --keep 3";
        };
      };

      nixpkgs.config = {
        allowUnfree = true;
      };

      nix = {
        # package = pkgs.nixVersions.nix_2_31;

        # pin the registry so `nix run nixpkgs#foo` uses the system's nixpkgs
        # instead of the moving global registry rev
        registry.nixpkgs.flake = inputs.nixpkgs;

        # Resource usage and management
        daemonCPUSchedPolicy = "idle";
        daemonIOSchedClass = "idle";
        daemonIOSchedPriority = 7;

        settings = {
          nix-path = [
            "nixpkgs=${inputs.nixpkgs}"
            "home-manager=${inputs.home-manager}"
          ];

          experimental-features = [
            "nix-command" # The new `nix ...` commands
            "flakes" # flake support
            "auto-allocate-uids"
            "cgroups"
            "fetch-closure"
            "recursive-nix"
            "pipe-operators" # new pipe operator `|>`
          ]
          ++
            lib.optional (lib.versionAtLeast (lib.versions.majorMinor config.nix.package.version) "2.19")
              # Allow the use of the impure-env setting.
              "configurable-impure-env"
          ++
            lib.optional (lib.versionOlder (lib.versions.majorMinor config.nix.package.version) "2.18")
              # allows to drop references from filesystem images
              "discard-references";

          # ncro must be the *only* substituter to be fully effective; it
          # proxies the upstreams configured in services.ncro below.
          # directSubstituters (see let above) is the fallback for when
          # ncro is disabled.
          substituters = lib.mkForce [ "http://${config.services.ncro.settings.server.listen}" ];
          trusted-public-keys = [
            "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "numtide.cachix.org-1:2ps1kLBUWjxIneOy1Ik6cQjb41X0iXVXeHigGmycPPE="
            "raspberry-pi-nix.cachix.org-1:WmV2rdSangxW0rZjY/tBvBDSaNFQ3DyEQsVw8EvHn9o="
            "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4="
            "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
          ];

          keep-outputs = true;
          warn-dirty = false;
          keep-derivations = true;

          system-features = [
            "big-parallel"
            "recursive-nix"
            "uid-range"
            "nixos-test"
            "benchmark"
            "kvm"
          ];

          # Free up to 1GiB whenever there is less than 100MiB left.
          min-free = 512 * 1024 * 1024;
          max-free = 3000 * 1024 * 1024;

          # Fallback quickly if substituters are not available.
          connect-timeout = 5;

          # The default at 10 is rarely enough.
          log-lines = 25;

          auto-optimise-store = true;
          auto-allocate-uids = true;
          builders-use-substitutes = true;
          max-jobs = "auto";

          trusted-users = [
            "root"
            "@wheel"
          ];
        };
      };

      services.ncro = {
        enable = true;
        socketActivation = true;
        settings = {
          server.listen = "127.0.0.1:8642";

          upstreams = [
            {
              url = "https://cache.nixos.org";
              priority = 10;
              public_key = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
            }
            {
              url = "https://nix-community.cachix.org";
              priority = 20;
              public_key = "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=";
            }
            {
              url = "https://numtide.cachix.org";
              priority = 30;
              public_key = "numtide.cachix.org-1:2ps1kLBUWjxIneOy1Ik6cQjb41X0iXVXeHigGmycPPE=";
            }
            {
              url = "https://nix-gaming.cachix.org";
              priority = 40;
              public_key = "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4=";
            }
            {
              url = "https://raspberry-pi-nix.cachix.org";
              priority = 50;
              public_key = "raspberry-pi-nix.cachix.org-1:WmV2rdSangxW0rZjY/tBvBDSaNFQ3DyEQsVw8EvHn9o=";
            }
            {
              url = "https://cache.nixos-cuda.org";
              priority = 60;
              public_key = "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=";
            }
          ];

          logging.timestamps = false;
        };
      };

      # Make builds to be more likely killed than important services.
      # 100 is the default for user slices and 500 is systemd-coredumpd@
      # We rather want a build to be killed than our precious user sessions as builds can be easily restarted.
      systemd.services.nix-daemon.serviceConfig.OOMScoreAdjust = 250;
    };

  flake.nixosModules.nix-interactive-machine =
    { ... }:
    {
      imports = [ self.nixosModules.nix ];
      nix = {
        # Resource usage and management
        daemonCPUSchedPolicy = "idle";
        daemonIOSchedClass = "idle";
        daemonIOSchedPriority = 7;
      };
    };
}
