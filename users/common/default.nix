{
  inputs,
  pkgs,
  lib,
  ...
}:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  environment.systemPackages = with pkgs; [
    gdu
    duf
    magic-wormhole-rs
    trash-cli
    lazygit
  ];

  home-manager = {
    useGlobalPkgs = true;
    extraSpecialArgs = { inherit inputs; };
    backupFileExtension = "backup";
    sharedModules = [
      inputs.nix-colors.homeManagerModules.default

      (
        { osConfig, ... }:
        {
          colorScheme = inputs.nix-colors.colorSchemes.gruvbox-material-dark-medium;
          home.stateVersion = lib.mkDefault osConfig.system.stateVersion;
        }
      )

      ./programs
    ];
  };
}
