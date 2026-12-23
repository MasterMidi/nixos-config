{ self, ... }:
{
  flake.nixosModules.nix-builder-server =
    { config, lib, ... }:
    let
      me = self.inventory.builders.${config.networking.hostName} or null;
      isBuilder = me != null;
    in
    {
      users.users.nix-builder = lib.mkIf isBuilder {
        isNormalUser = true;
        description = "Dedicated user for Nix remote builds";
        openssh.authorizedKeys.keys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII3ZeO9E/rTCksjm70SEU6WH4VnJnKrVelpSEieCTtCx nix-remote-builder"
        ];
      };

      nix.settings.trusted-users = lib.mkIf isBuilder [ "nix-builder" ];

      boot.binfmt.emulatedSystems = lib.mkIf isBuilder (builtins.filter (s: s != me.system) me.systems);
    };
}
