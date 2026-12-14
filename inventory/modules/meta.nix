{ lib, ... }:
{
  options.meta = lib.mkOption {
    type = lib.types.submodule {
      options = {
        timeZone = lib.mkOption { type = lib.types.str; };
        dnsResolvers = lib.mkOption { type = lib.types.listOf lib.types.str; };
        email = lib.mkOption {
          type = lib.types.submodule {
            options = {
              personal = lib.mkOption { type = lib.types.str; };
              work = lib.mkOption { type = lib.types.str; };
              postmaster = lib.mkOption {
                type = lib.types.submodule {
                  options = {
                    mgrlab = lib.mkOption { type = lib.types.str; };
                    personal = lib.mkOption { type = lib.types.str; };
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
