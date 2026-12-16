# rEFInd bootloader module with a Nix-driven config builder.
{ ... }:
{
  flake.nixosModules.refind = ./_refind;
}
