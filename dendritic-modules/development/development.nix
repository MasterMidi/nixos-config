# Cross-cutting developer toolchains: android, dotnet, rust.
{ ... }:
{
  flake.nixosModules.development = ./_development;
}
