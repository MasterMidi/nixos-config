{ lib, pkgs, ... }:
{
  networking.hostName = "hyperion";

  # NixOS-WSL has no xdg-open integration; xdg-open falls back to $BROWSER
  environment.sessionVariables.BROWSER = lib.getExe pkgs.wsl-open;

  programs = {
    git = {
      enable = true;
      lfs.enable = true;
      prompt.enable = true;
    };
    lazygit.enable = true;
  };

  wsl = {
    enable = true;
    docker-desktop.enable = true;
    wslConf.automount.root = "/mnt";
    wslConf.interop.appendWindowsPath = false;
    wslConf.network.generateHosts = false;
    wslConf.network.generateResolvConf = false;
    defaultUser = "michael";
    startMenuLaunchers = true;
    extraBin = [
      { src = "${pkgs.coreutils}/bin/test"; }
    ];
  };

  services.resolved.enable = true;

  system.stateVersion = "25.05";
}
