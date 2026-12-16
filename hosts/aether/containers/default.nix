{ pkgs, self, ... }:
{
  imports = [
    self.nixosModules.compose
    self.nixosModules.podman-auto-update
    ./pangolin

    ./vaultwarden.nix
  ];

  virtualisation.containers.enable = true;
  virtualisation.podman = {
    enable = true;
    autoPrune.enable = true;
    autoUpdate.enable = true;
    defaultNetwork.settings = {
      # Required for container networking to be able to use names.
      dns_enabled = true;

    };
  };
}
