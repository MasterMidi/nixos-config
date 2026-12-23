{ config, ... }:
let
  lib = import ../lib.nix;

  check = lib.check;

  builderAssertions = builtins.concatLists (
    builtins.map (
      name:
      let
        b = config.builders.${name};
        host = config.hosts.${name} or null;
      in
      check (host != null) "builders.${name}: unknown host (not in hosts)"
      ++ (
        if host != null then
          check (
            b.system == host.system
          ) "builders.${name}.system '${b.system}' does not match hosts.${name}.system '${host.system}'"
        else
          [ ]
      )
      ++ check (builtins.elem b.system b.systems) "builders.${name}.system '${b.system}' is not listed in builders.${name}.systems"
      ++ check (b.maxJobs >= 1) "builders.${name}.maxJobs must be at least 1"
      ++ check (b.speedFactor >= 1) "builders.${name}.speedFactor must be at least 1"
    ) (builtins.attrNames config.builders)
  );
in
{
  config.assertions = builderAssertions;
}
