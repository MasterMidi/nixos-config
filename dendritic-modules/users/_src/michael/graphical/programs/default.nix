{ ... }:
{
  imports = [
    ./discord

    ./nautilus
    ./rofi
    ./waybar
    ./wlogout
    ./firefox.nix

    ./kitty.nix
    ./spotify.nix

    ./zathura.nix
    ./cliphist.nix
    ./mako.nix
    ./hypridle.nix
  ];

  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      monospace = [ "JetBrainsMono NF" ];
      sansSerif = [ "Inter" ];
    };
  };

  home.sessionVariables = {
    TERM_PROGRAM = "kitty";
    BROWSER = "firefox";
    FILE_BROWSER = "nautilus";
  };
}
