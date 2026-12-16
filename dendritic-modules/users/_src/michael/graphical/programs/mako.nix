{ config, ... }:
{
  services.mako = {
    enable = true;
    settings = with config.colorScheme.palette; {
      default-timeout = 3000;
      ignore-timeout = false;
      sort = "-time";
      layer = "overlay";
      background-color = "#${base00}";
      width = 300;
      height = 100;
      border-size = 2;
      border-color = "#${base03}";
      border-radius = 17;
      icons = true;
      max-icon-size = 64;
      font = "${builtins.head config.fonts.fontconfig.defaultFonts.monospace} 10";
      anchor = "top-right";
      markup = true;
      actions = true;

      "urgency=low" = {
        border-color = "#${base07}";
      };
      "urgency=normal" = {
        border-color = "#${base09}";
      };
      "urgency=high" = {
        border-color = "#${base08}";
        default-timeout = 0;
      };
      "category=mpd1" = {
        default-timeout = 20000;
        group-by = "category";
      };
    };
  };
}
