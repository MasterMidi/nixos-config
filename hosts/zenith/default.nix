{
  config,
  inputs,
  self,
  ...
}:
{
  flake = {
    nixosConfigurations.zenith = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {
        inherit inputs self;
      };
      modules = [
        self.nixosModules.nix-builder

        self.nixosModules.hyprland
        self.nixosModules.tailscale
        self.nixosModules.netbird-client
        self.nixosModules.pangolin-client
        self.nixosModules.zed
        self.nixosModules.thunderbird
        self.nixosModules.gaze-zenith
        self.nixosModules.storagebox-manual
        self.nixosModules.llama-cpp-router

        ./services
        ./configuration.nix
        ./development.nix
        self.nixosModules.gaming
        ./graphical.nix
        ./hardware.nix
        self.nixosModules.facter
        ./secrets
        self.nixosModules.security
        ./sound.nix
        ./system.nix
        ./virtualization.nix

        self.nixosModules.common
        self.nixosModules.k8s-cluster-administration
        self.nixosModules.fw-updates
        self.nixosModules.avahi
        self.nixosModules.monitor-control
        self.nixosModules.nix-interactive-machine
        self.nixosModules.sops
        self.nixosModules.bluetooth
        self.nixosModules.sound
        self.nixosModules.sound-wh-1000xm3
        self.nixosModules.boot-splash-screen

        self.nixosModules.users-root
        self.nixosModules.users-michael-zenith
        {
          home-manager.users.michael.imports = [
            self.homeModules.git
            self.homeModules.k8s-cluster-administration
            self.homeModules.hyprland
            self.homeModules.jujutsu
            self.homeModules.opencode
            self.homeModules.thunderbird
            self.homeModules.tuxedo
            self.homeModules.zed
            self.homeModules.devenv
            self.homeModules.mistral-vibe
            self.homeModules.agent-skills
          ];
        }
      ];
    };
    diskoConfigurations.zenith = import ./disko.nix;
  };

  deploy.nodes.zenith = {
    hostname = "zenith";
    profiles.system = {
      sshUser = "root";
      path = config.deploy.lib.x86_64-linux.activate.nixos self.nixosConfigurations.zenith;
      remoteBuild = true;
    };
  };

  builder.zenith = {
    hostName = "zenith";
    system = "x86_64-linux";
    systems = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    maxJobs = 8;
    speedFactor = 3;
    supportedFeatures = [
      "nixos-test"
      "benchmark"
      "big-parallel"
      "kvm"
    ];
    # IMPORTANT: The SSH host key of the builder machine itself
    hostPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI...<zenith-host-key-here>";
  };
}
