# The root user with home-manager.
{ ... }:
{
  flake.nixosModules.users-root = ./_src/root/common.nix;
}
