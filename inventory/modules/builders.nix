{ lib, ... }:
{
  options.builders = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          system = lib.mkOption {
            type = lib.types.enum [
              "x86_64-linux"
              "aarch64-linux"
            ];
          };
          systems = lib.mkOption {
            type = lib.types.listOf (
              lib.types.enum [
                "x86_64-linux"
                "aarch64-linux"
              ]
            );
            default = [ ];
          };
          maxJobs = lib.mkOption {
            type = lib.types.int;
            default = 1;
          };
          speedFactor = lib.mkOption {
            type = lib.types.int;
            default = 1;
          };
          supportedFeatures = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "nixos-test"
              "benchmark"
              "big-parallel"
              "kvm"
            ];
          };
          hostPublicKey = lib.mkOption { type = lib.types.str; };
        };
      }
    );
  };
}
