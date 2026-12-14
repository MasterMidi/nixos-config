{
  inputs,
  ...
}:
let
  lib = inputs.nixpkgs.lib;

  invlib = import ./lib.nix;

  eval = lib.evalModules {
    modules = [
      ./modules
      ./assertions
      ./data
    ];
  };

  failed = map (a: a.message) (lib.filter (a: !a.assertion) eval.config.assertions);
in
{
  flake.inventory =
    if failed == [ ] then
      (removeAttrs eval.config [ "assertions" ])
      // {
        lib = invlib // (invlib.bindMaintenance eval.config.maintenance);
      }
    else
      throw "fleet inventory validation failed:\n${builtins.concatStringsSep "\n" failed}";
}
