# VFIO/KVMFR passthrough (AMD GPU). Requires the host to also configure
# virtualisation.* options defined in this module.
{ ... }:
{
  flake.nixosModules.vfio = ./_vfio;
}
