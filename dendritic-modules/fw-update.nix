{ ... }:
{
  flake.nixosModules.fw-updates =
    { ... }:
    {
      hardware.enableRedistributableFirmware = true;

      services.fwupd.enable = true;

      systemd.services.fwupd-refresh = {
        serviceConfig = {
          Restart = "on-failure";
          RestartSec = "20";
        };
        unitConfig = {
          StartLimitIntervalSec = 100;
          StartLimitBurst = 5;
        };
      };
    };
}
