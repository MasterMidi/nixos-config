{ inputs, ... }:
{
  imports = [ inputs.flake-parts.flakeModules.modules ];
  flake.modules.nixos = {
    vfio = ./vfio;
    refind = ./refind;
    compose = ./compose;
    development = ./development;
    jdupes = ./jdupes;
    llama-cpp-router = ./llama-cpp-router;
    openthread-border-router = ./openthread-border-router;
    podman-auto-update = ./podman-auto-update;
    sops-output = ./sops;
  };
}
