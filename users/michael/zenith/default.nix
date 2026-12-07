{ pkgs, ... }:
{
  imports = [
    ../graphical
  ];

  users.users.michael.extraGroups = [ "dialout" ];

  home-manager.users.michael = {
    home.stateVersion = "23.05";

    # btop 1.4.8's amdgpu sysfs fallback segfaults when an AMD GPU is
    # runtime-suspended (aristocratos/btop#1973): suspended cards' hwmon nodes
    # read EBUSY, so the power-sample deque stays empty while power monitoring
    # stays marked supported, and Gpu::draw calls back() on the empty deque.
    # Zenith is the only host with AMD GPUs, and its idle dGPU is
    # runtime-suspended (supergfxd), so btop crashed on most starts here.
    # rocmSupport patchelfs librocm_smi64.so into btop's RPATH so it uses the
    # ROCm SMI backend, which disables failed monitors instead of leaving
    # empty deques behind.
    programs.btop.package = pkgs.btop.override { rocmSupport = true; };

    home.packages = with pkgs; [
      # Gaming
      r2modman
      heroic
      adwsteamgtk
      # prismlauncher
      # modrinth-app

      # Media
      # jellyfin-media-player
    ];

    wayland.windowManager.hyprland.settings.monitor =
      let
        # monitor = config.facter.report.hardware.monitor |> builtins.head |> lib.findFirst (x: x.type == "monitor") {};
        monitor_xiomi = {
          width = 3440;
          height = 1440;
          vertical_frequency = 120; # 144
        };
        monitor_asus = {
          width = 1920;
          height = 1080;
          vertical_frequency = 75; # 60 pushing it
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
