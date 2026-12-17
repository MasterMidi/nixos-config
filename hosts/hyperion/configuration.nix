{ lib, pkgs, ... }:
{
  networking.hostName = "hyperion";

  # WSL terminals never create a logind session, so without lingering the
  # user manager — and /run/user/1000 — never starts, and anything using
  # $XDG_RUNTIME_DIR (devenv shells, user services) fails with EACCES.
  users.users.michael.linger = true;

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
