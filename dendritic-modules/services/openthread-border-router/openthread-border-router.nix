# OpenThread border router service + the package it consumes. The overlay
# entry exists so hosts can pull the patched package via nixpkgs.overlays.
{ ... }:
{
  flake.nixosModules.openthread-border-router = ./_module.nix;

  flake.overlays.default = final: prev: {
    openthread-border-router = prev.callPackage ./_package { };
  };

  perSystem =
    { pkgs, ... }:
    {
      packages.openthread-border-router = pkgs.callPackage ./_package { };
    };
}
