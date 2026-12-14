{ lib, ... }:
{
  options.storage = lib.mkOption {
    type = lib.types.submodule {
      options = {
        storageBox = lib.mkOption {
          type = lib.types.submodule {
            options = {
              sshPort = lib.mkOption { type = lib.types.port; };
              subaccounts = lib.mkOption {
                type = lib.types.attrsOf (
                  lib.types.submodule {
                    options = {
                      username = lib.mkOption { type = lib.types.str; };
                      fqdn = lib.mkOption { type = lib.types.str; };
                      home = lib.mkOption { type = lib.types.str; };
                      access = lib.mkOption { type = lib.types.listOf lib.types.str; };
                    };
                  }
                );
              };
            };
          };
        };
      };
    };
  };
}
