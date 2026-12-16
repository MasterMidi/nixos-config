# Shared home-manager wiring + CLI programs for all users.
{ ... }:
{
  flake.nixosModules.users-common = ./_src/common;
}
