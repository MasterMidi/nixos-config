{
  pkgs,
  config,
  ...
}:
{

  services.xserver.enable = true;

  services.displayManager.gdm = {
    enable = true;
    autoSuspend = false;
  };

  systemd.tmpfiles.rules = [
    "L+ /run/gdm/.config/monitors.xml - - - - ${./monitors.xml}"
  ];

  programs.dconf = {
    enable = true;
    profiles = {
      gdm.databases = [
        {
          settings = {
            "org/gnome/desktop/interface" = {

            };
          };
        }
      ];
    };
  };

  services.xserver.xkb = {
    layout = "dk";
    variant = "nodeadkeys";
  };

  services.gvfs.enable = true;

}
