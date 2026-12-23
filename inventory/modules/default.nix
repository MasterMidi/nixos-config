# The schema is fully
# strict - every key present in data/ must be declared here first, so
# undeclared keys (typos like `tsgs`) are eval errors instead of being
# silently ignored.
{ lib, ... }:
{
  imports = [
    ./hosts.nix
    ./builders.nix
    ./networks.nix
    ./domains.nix
    ./storage.nix
    ./maintenance.nix
    ./meta.nix
  ];

  options.assertions = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          assertion = lib.mkOption { type = lib.types.bool; };
          message = lib.mkOption { type = lib.types.str; };
        };
      }
    );
    default = [ ];
  };
}
