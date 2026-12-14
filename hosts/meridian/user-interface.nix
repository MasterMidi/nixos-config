{ pkgs, ... }:
{

  services.displayManager.gdm.enable = true;

  programs.hyprland = {
    enable = true;
  };
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland
      xdg-desktop-portal-gtk
    ];
  };

  services.xserver.enable = true;

  services.xserver.xkb = {
    layout = "dk";
    variant = "nodeadkeys";
  };

  console.keyMap = "dk-latin1";
}
