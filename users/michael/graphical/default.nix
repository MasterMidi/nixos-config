{ pkgs, ... }:
{
  imports = [
    ../common
  ];

  environment.pathsToLink = [
    "/share/applications"
    "/share/xdg-desktop-portal"
  ];

  home-manager.users.michael = {
    imports = [
      ./programs
      ./services
      ./theme
    ];

    fonts.fontconfig = {
      enable = true;
      defaultFonts = {
        monospace = [ "JetBrainsMono NF" ];
        sansSerif = [ "Inter" ];
      };
    };

    services.mpris-proxy.enable = true;
    services.playerctld.enable = true;

    home.packages = with pkgs; [
      prusa-slicer
      jellyfin-desktop

      xdg-utils
      envsubst
      jq
      tldr
      hyprpicker
      libnotify
      trash-cli
      pix
      mousepad
      obsidian
      overskride

      pipes-rs

      nerd-fonts.jetbrains-mono
      inter
    ];
  };
}
