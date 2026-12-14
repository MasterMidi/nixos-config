{ pkgs, ... }:
{
  imports = [
    ../graphical
  ];

  users.users.michael.extraGroups = [ "dialout" ];

  home-manager.users.michael = {
    home.stateVersion = "23.05";

    # btop 1.4.8's amdgpu sysfs fallback segfaults when an AMD GPU is

    programs.btop.package = pkgs.btop.override { rocmSupport = true; };

    home.packages = with pkgs; [

      r2modman
      heroic
      adwsteamgtk

    ];

    wayland.windowManager.hyprland.settings.monitor =
      let

        monitor_xiomi = {
          width = 3440;
          height = 1440;
          vertical_frequency = 120;
        };
        monitor_asus = {
          width = 1920;
          height = 1080;
          vertical_frequency = 75;
        };
      in
      [
        {
          output = "DP-2";
          mode = "${monitor_xiomi.width |> toString}x${monitor_xiomi.height |> toString}@${
            monitor_xiomi.vertical_frequency |> toString
          }";
          position = "1920x0";
          scale = 1;
        }
        {
          output = "HDMI-A-2";
          mode = "${monitor_asus.width |> toString}x${monitor_asus.height |> toString}@${
            monitor_asus.vertical_frequency |> toString
          }";
          position = "0x275";
          scale = 1;
        }
      ];
  };
}
