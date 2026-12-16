# Extends sops-nix templates with attrSet/toFile support. Optional aspect:
# import together with the `sops` aspect when templates are needed.
{ ... }:
{
  flake.nixosModules.sops-templates = ./_sops-templates.nix;
}
