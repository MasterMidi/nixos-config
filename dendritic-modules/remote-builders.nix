{ self, ... }:
{
  flake.nixosModules.remote-builders =
    { config, lib, ... }:
    let
      builders = lib.filterAttrs (
        hostName: _: hostName != config.networking.hostName
      ) self.inventory.builders;
    in
    {
      nix = {
        distributedBuilds = true;
        buildMachines = lib.mapAttrsToList (hostName: b: {
          inherit hostName;
          inherit (b)
            systems
            maxJobs
            speedFactor
            supportedFeatures
            ;
          protocol = "ssh-ng";
          sshUser = "nix-builder";
          sshKey = config.sops.secrets.NIX_BUILDER_SSH_KEY.path;
        }) builders;
      };

      sops.secrets.NIX_BUILDER_SSH_KEY = {
        sopsFile = ../secrets/nix-builder.sops.yaml;
        path = "/root/.ssh/nix-builder-key";
        owner = "root";
        group = "root";
        mode = "0400";
      };

      programs.ssh.knownHosts = lib.mapAttrs (_: b: {
        publicKey = b.hostPublicKey;
      }) self.inventory.builders;
    };
}
