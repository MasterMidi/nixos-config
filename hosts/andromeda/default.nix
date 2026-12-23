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
        self.nixosModules.k8s-cluster-administration
        self.nixosModules.k3s-node-server
        self.nixosModules.k3s-gpu-nvidia-andromeda
        self.nixosModules.tailscale
        self.nixosModules.netbird-client
        self.nixosModules.remote-builders
        self.nixosModules.nix-builder-server

        ./configuration.nix
        ./containers
        self.nixosModules.facter
        ./hardware.nix
        ./secrets
        ./home-assistant.nix
        ./ncps.nix

        self.nixosModules.common
        self.nixosModules.fw-updates
        self.nixosModules.avahi
        self.nixosModules.nix
        self.nixosModules.sops

        self.nixosModules.users-root
        self.nixosModules.users-michael-server

        {
          home-manager.users.michael.imports = [
            self.homeModules.k8s-cluster-administration
          ];
        }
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
