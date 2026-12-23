{
  config,
  inputs,
  self,
  ...
}:
{
  flake = {
    nixosConfigurations.aether = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {
        inherit inputs self;
      };
      modules = [
        inputs.srvos.nixosModules.server
        inputs.laya-mta-mailtag.nixosModules.default
        self.nixosModules.tailscale
        self.nixosModules.netbird-client
        self.nixosModules.netbird-server
        self.nixosModules.remote-builders

        ./configuration.nix
        ./containers
        ./mailserver.nix
        ./backup.nix
        ./secrets
        ./disko.nix

        self.nixosModules.common
        self.nixosModules.nix
        self.nixosModules.sops

        self.nixosModules.users-root
        self.nixosModules.users-michael-server
      ];
    };
  };

  deploy.nodes.aether = {
    hostname = "aether";
    profiles.system = {
      sshUser = "root";
      path = config.deploy.lib.x86_64-linux.activate.nixos self.nixosConfigurations.aether;
      remoteBuild = false;
    };
  };
}
