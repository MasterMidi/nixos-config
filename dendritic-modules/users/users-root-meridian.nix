# Meridian-specific root home-manager state version. Currently unreferenced;
# kept for when meridian needs root HM customizations again.
{ ... }:
{
  flake.nixosModules.users-root-meridian = ./_src/root/meridian.nix;
}
