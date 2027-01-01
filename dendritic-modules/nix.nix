{ self, ... }:
{
  flake.nixosModules.nix =
    {
      lib,
      inputs,
      config,
      pkgs,
      ...
    }:
    let
      # the fleet's public binary caches — single source of truth for ncro's
      # upstream races and nix.settings.trusted-public-keys below
      cacheUpstreams = [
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

      # the fleet's own cache on andromeda (hosts/andromeda/ncps.nix): a push
      # store with cache.nixos.org as its single pull-through upstream (ncps
      # requires one). Pushed paths answer with instant SQLite hits and win

      ncpsUpstream = {
        url = "http://andromeda:8501";
        priority = 1;
        public_key = "ncps-andromeda:BPWmmUAiyVX9BHooBmBIwesb/OdKX7O99qBpSb5PfkA=";
      };
    in
    {
      imports = [
        inputs.determinate.nixosModules.default
        inputs.ncro.nixosModules.ncro
        ./nix/_modules/ncps-upload.nix
      ];

      documentation = {
        enable = true;
        doc.enable = false;
        man.enable = true;
        dev.enable = false;
      };

      programs.nh = {
        enable = true;
        flake = "/etc/nixos";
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

        # pin the registry so `nix run nixpkgs#foo` uses the system's nixpkgs

        registry.nixpkgs.flake = inputs.nixpkgs;

        daemonCPUSchedPolicy = "idle";
        daemonIOSchedClass = "idle";
        daemonIOSchedPriority = 7;

        settings = {
          nix-path = [
            "nixpkgs=${inputs.nixpkgs}"
            "home-manager=${inputs.home-manager}"
          ];

          experimental-features = [
            "nix-command"
            "flakes"
            "auto-allocate-uids"
            "cgroups"
            "fetch-closure"
            "recursive-nix"
            "pipe-operators"
          ]
          ++
            lib.optional (lib.versionAtLeast (lib.versions.majorMinor config.nix.package.version) "2.19")

              "configurable-impure-env"
          ++
            lib.optional (lib.versionOlder (lib.versions.majorMinor config.nix.package.version) "2.18")

              "discard-references";

          # NOTE: Determinate Nixd force-enables `cnsa` and `provenance` in the
          # `extra-experimental-features` line it writes into /etc/nix/nix.conf
          # *after* the `!include nix.custom.conf`, so they cannot be dropped
          # from the NixOS side — this list is merged, never replaced. That is
          # fine for the fleet cache: ncps (0.10.1) rejects narinfo uploads
          # containing the `Provenance` key, and
          # dendritic-modules/nix/_modules/ncps-upload.nix works around it by
          # running the upload client with an isolated NIX_CONF_DIR that has
          # `provenance` disabled (the key is rendered by the client process,
          # not the daemon). The daemon still records provenance locally.

          # ncro must be the *only* substituter to be fully effective; it
          # proxies the upstreams configured in services.ncro below.
          substituters = lib.mkForce [ "http://${config.services.ncro.settings.server.listen}" ];
          # Fall back to building from source when a substituter errors
          # (5xx/network) instead of aborting the build. Determinate Nix
          # defaults fallback=false, which turned 347 root-owned, unreadable
          # NARs in the fleet cache (ncps on andromeda, created by the
          # 2026-12-29 chunk-to-nar migration run as root) into hard deploy
          # failures even when the .drv was local and trivial.
          fallback = true;
          # derived from cacheUpstreams above; adding a public cache is a

          trusted-public-keys = map (u: u.public_key) (cacheUpstreams ++ [ ncpsUpstream ]);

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

          min-free = 512 * 1024 * 1024;
          max-free = 3000 * 1024 * 1024;

          connect-timeout = 5;

          log-lines = 25;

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

          # ncps first (wins races that matter: our private paths), then the
          # public caches — see the cacheUpstreams let above
          upstreams = [ ncpsUpstream ] ++ cacheUpstreams;

          logging.timestamps = false;
        };
      };

      nix.optimise = {
        automatic = true;
        dates = "weekly";
      };

      # 100 is the default for user slices and 500 is systemd-coredumpd@

      systemd.services.nix-daemon.serviceConfig.OOMScoreAdjust = 250;

      assertions = [
        {
          assertion = pkgs.ncps.version == "0.10.1";
          message = ''
            ncps has moved past 0.10.1 (nixpkgs now provides ${pkgs.ncps.version}).
            ncps 0.10.1 on andromeda rejects narinfo uploads containing the
            "Provenance" key (HTTP 500 "unknown key Provenance"), which is why
            dendritic-modules/nix/_modules/ncps-upload.nix runs the upload
            client with an isolated NIX_CONF_DIR that has the `provenance`
            experimental feature disabled. Re-evaluate whether ${pkgs.ncps.version}
            accepts the Provenance narinfo key — if it does, drop the isolated
            config in ncps-upload.nix and this assertion.
          '';
        }
      ];
    };

  flake.nixosModules.nix-interactive-machine =
    {
      config,
      pkgs,
      ...
    }:
    {
      imports = [ self.nixosModules.nix ];
      nix = {

        daemonCPUSchedPolicy = "idle";
        daemonIOSchedClass = "idle";
        daemonIOSchedPriority = 7;
      };

      # tack, the flake-input pin manager (see .tack/pins.toml) — until now
      # only in the repo devshell; interactive machines get it system-wide.
      environment.systemPackages = [ pkgs.tack ];

      # GitHub token for tack, which authenticates with GITHUB_TOKEN/GH_TOKEN.
      # Rendered from secrets/github-token.sops.yaml, encrypted to michael and
      # the interactive hosts only (see .sops.yaml). Put the real token in with
      # `sops secrets/github-token.sops.yaml`, e.g. from `gh auth token`.
      sops.secrets.GH_TOKEN = {
        sopsFile = ../secrets/github-token.sops.yaml;
        group = "users";
        mode = "0440";
      };

      # Export GH_TOKEN when a shell starts (login shells via /etc/profile,
      # interactive bash via /etc/bashrc). The token is read from the sops
      # secret at runtime, so only its path is baked into the store.
      environment.shellInit = ''
        if [ -r ${config.sops.secrets.GH_TOKEN.path} ]; then
          GH_TOKEN="$(cat ${config.sops.secrets.GH_TOKEN.path})"
          export GH_TOKEN
        fi
      '';
    };
}
