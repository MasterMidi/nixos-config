# Auto-update timers for podman containers.
{ ... }:
{
  flake.nixosModules.podman-auto-update = ./_podman-auto-update.nix;
}
