{ ... }:
{
  flake.nixosModules.monitor-control =
    { config, pkgs, ... }:
    {
      hardware.i2c.enable = true;
      users.users.michael.extraGroups = [ "i2c" ];

      boot.extraModulePackages = [ config.boot.kernelPackages.ddcci-driver ];
      boot.kernelModules = [
        "i2c-dev"
        "ddcci_backlight"
      ];

      environment.systemPackages = with pkgs; [
        ddcutil
        brightnessctl
      ];
    };
}
