{ ... }:
{
  flake.nixosModules.hyprlock =
    { ... }:
    {

      security.pam.services.hyprlock.unixAuth = true;
    };

  flake.homeModules.hyprlock-meridian = # based on https://github.com/zDyanTB/Hypraether/blob/master/.config/hypr/hyprlock.conf
    { config, ... }:
    let
      theme = config.colorScheme.palette;
      font_family = builtins.head config.fonts.fontconfig.defaultFonts.monospace;
    in
    {
      programs.hyprlock = {
        enable = true;

        settings = {
          general.hide_cursor = false;

          background = [
            {
              path = "${config.xdg.userDirs.pictures}/wallpapers/fuck you nvidia.png";
              blur_size = 5;
              blur_passes = 3;
            }
          ];

          input-field = [
            {
              monitor = "eDP-1";

              size = "300, 50";

              outline_thickness = 2;

              outer_color = "rgb(${theme.base04})";
              inner_color = "rgb(${theme.base00})";
              font_color = "rgb(${theme.base0D})";

              fade_on_empty = false;
              placeholder_text = ''<span font_family="${font_family}" foreground="##${theme.base0D}">Password...</span>'';

              dots_spacing = 0.3;
              dots_center = true;
            }
          ];

          label = [
            {
              text = "$TIME";
              inherit font_family;
              font_size = 50;
              color = "rgb(${theme.base00})";

              position = "0, 80";

              valign = "center";
              halign = "center";
            }
          ];
        };
      };
    };
}
