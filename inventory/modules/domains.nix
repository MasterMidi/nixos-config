{ lib, ... }:
{
  options.domains = lib.mkOption {
    type = lib.types.submodule {
      options = {
        zones = lib.mkOption {
          type = lib.types.submodule {
            options = {
              primary = lib.mkOption { type = lib.types.str; };
              personal = lib.mkOption { type = lib.types.str; };
            };
          };
        };
        externalPersonalApexIPv4 = lib.mkOption { type = lib.types.str; };
        services = lib.mkOption {
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                fqdn = lib.mkOption { type = lib.types.str; };
                hosts = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  description = "Hosts where the service is configured, not necessarily where its traffic terminates - routing is decided per-ingress (pangolin resources, cloudflared tunnel, traefik labels).";
                };
              };
            }
          );
        };
      };
    };
  };
}
