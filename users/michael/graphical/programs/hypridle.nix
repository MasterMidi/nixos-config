{
  pkgs,
  inputs,
  ...
}:
let
  brightnessctl = "${pkgs.brightnessctl}/bin/brightnessctl";
in
{

  services.hypridle = {
    enable = false;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch dpms on";
      };
      listener = [
        {
          timeout = 250;
          on-timeout = "${brightnessctl} -s set 10";
          on-resume = "${brightnessctl} -r";
        }

        {
          timeout = 5;
          on-timeout = "${brightnessctl} -sd platform::kbd_backlight set 0";
          on-resume = "${brightnessctl} -rd platform::kbd_backlight";
        }

        {
          timeout = 300;
          on-timeout = "loginctl lock-session";
        }

        {
          timeout = 330;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }

        {
          timeout = 1800;
          on-timeout = "systemctl suspend";
        }
      ];
    };
  };
}
