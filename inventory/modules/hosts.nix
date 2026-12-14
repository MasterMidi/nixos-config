{ lib, ... }:
{
  options.hosts = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          system = lib.mkOption {
            type = lib.types.enum [
              "x86_64-linux"
              "aarch64-linux"
            ];
          };
          role = lib.mkOption {
            type = lib.types.enum [
              "server"
              "desktop"
              "iso"
            ];
          };
          description = lib.mkOption { type = lib.types.str; };
          lanIPv4 = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
          };
          tailscaleIPv4 = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
          };
          public = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.submodule {
                options = {
                  ipv4 = lib.mkOption { type = lib.types.str; };
                  ipv6 = lib.mkOption { type = lib.types.str; };
                  ipv6Prefix = lib.mkOption { type = lib.types.str; };
                };
              }
            );
            default = null;
          };
          deploy = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.submodule {
                options.hostname = lib.mkOption { type = lib.types.str; };
              }
            );
            default = null;
            description = "Mirrors the deploy-rs node hostname - the dply target - not DNS truth.";
          };
          tags = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
          };
          services = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
          };
        };
      }
    );
  };
}
