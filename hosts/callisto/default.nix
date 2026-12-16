{
  config,
  inputs,
  self,
  ...
}:
{
  flake = {
    nixosConfigurations.callisto = inputs.nixos-raspberrypi.lib.nixosSystem {
      specialArgs = {
        inherit inputs self;
        inherit (inputs) nixos-raspberrypi;
      };
      modules = [
        ./configuration.nix
        ./config.nix
        {

          imports = with inputs.nixos-raspberrypi.nixosModules; [
            raspberry-pi-5.base
            raspberry-pi-5.page-size-16k
            raspberry-pi-5.display-vc4
            raspberry-pi-5.bluetooth
          ];
        }

        self.nixosModules.common
        self.nixosModules.nix
        self.nixosModules.sops

        self.nixosModules.users-root
        self.nixosModules.users-michael-server
      ];
    };
  };

  deploy.nodes.callisto = {
    hostname = "callisto";
    profiles.system = {
      sshUser = "root";
      path = config.deploy.lib.aarch64-linux.activate.nixos self.nixosConfigurations.callisto;
      remoteBuild = true;
    };
  };
}
