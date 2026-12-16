# Michael's headless server profile.
{ ... }:
{
  flake.nixosModules.users-michael-server = ./_src/michael/server;
}
