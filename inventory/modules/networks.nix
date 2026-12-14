{ lib, ... }:
{
  options.networks = lib.mkOption {
    type = lib.types.submodule {
      options = {
        lan = lib.mkOption {
          type = lib.types.submodule {
            options = {
              cidr = lib.mkOption { type = lib.types.str; };
              description = lib.mkOption { type = lib.types.str; };
            };
          };
        };
        tailscale = lib.mkOption {
          type = lib.types.submodule {
            options = {
              cidr = lib.mkOption { type = lib.types.str; };
              description = lib.mkOption { type = lib.types.str; };
            };
          };
        };
        pangolin = lib.mkOption {
          type = lib.types.submodule {
            options = {
              cidr = lib.mkOption { type = lib.types.str; };
              description = lib.mkOption { type = lib.types.str; };
              gerbilStartPort = lib.mkOption { type = lib.types.port; };
            };
          };
        };
        k3s = lib.mkOption {
          type = lib.types.submodule {
            options = {
              description = lib.mkOption { type = lib.types.str; };
              podCIDR = lib.mkOption { type = lib.types.str; };
              serviceCIDR = lib.mkOption { type = lib.types.str; };
              apiPort = lib.mkOption { type = lib.types.port; };
              serverHost = lib.mkOption { type = lib.types.str; };
            };
          };
        };
        netbird = lib.mkOption {
          type = lib.types.submodule {
            options = {
              clientPort = lib.mkOption { type = lib.types.port; };
              clientInterface = lib.mkOption { type = lib.types.str; };
            };
          };
        };
        compose = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
        };
      };
    };
  };
}
