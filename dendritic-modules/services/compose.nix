# Declarative podman-compose services (virtualisation.oci-containers.compose).
{ ... }:
{
  flake.nixosModules.compose = ./_compose;
}
