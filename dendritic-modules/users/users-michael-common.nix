# The michael user: account, sops secrets and home-manager base.
{ ... }:
{
  flake.nixosModules.users-michael-common = ./_src/michael/common;
}
