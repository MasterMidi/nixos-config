{
  config,
  inputs,
  self,
  ...
}:
{
  flake = {
    nixosConfigurations.andromeda = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {
        inherit inputs self;
      };
      modules = [
        self.nixosModules.k8s-longhorn
        self.nixosModules.k3s-node-server
        self.nixosModules.k3s-gpu-nvidia-andromeda
        self.nixosModules.tailscale
        self.nixosModules.netbird-client
        self.nixosModules.nix-builder

        ./configuration.nix
        ./containers
        self.nixosModules.facter
        ./hardware.nix
        ./secrets
        ./home-assistant.nix
        ./ncps.nix

        # profiles
        ../../profiles/common.nix
        self.nixosModules.fw-updates
        self.nixosModules.avahi
        self.nixosModules.nix
        self.nixosModules.sops

        # Users
        ../../users/root/common.nix
        ../../users/michael/server
      ];
    };

  };

  deploy.nodes.andromeda = {
    hostname = "andromeda";
    profiles.system = {
      sshUser = "root";
      path = config.deploy.lib.x86_64-linux.activate.nixos self.nixosConfigurations.andromeda;
      remoteBuild = true;
      autoRollback = true;
      magicRollback = true;
    };
  };
}
