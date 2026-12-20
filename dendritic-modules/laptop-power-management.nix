{ self, ... }:
{
  flake.nixosModules.laptop-power-management =
    { config, ... }:
    {
      imports = [ self.nixosModules.zswap ];

      zswap = {
        enable = true;
        compressor = "lzo";
        maxPoolPercent = 50;
      };

      boot = {
        kernelParams = [
          "resume=/dev/disk/by-uuid/b4a62dea-af21-4e0a-92cf-9f7645844568"
        ];
        resumeDevice = "/dev/disk/by-uuid/b4a62dea-af21-4e0a-92cf-9f7645844568";
      };

      powerManagement.enable = true;
      # PPD owns the cpufreq governor on this machine (amd-pstate-epp only
      # offers performance/powersave), so powerManagement.cpuFreqGovernor is
      # deliberately not set: it would spawn a boot service fighting PPD.
      services.power-profiles-daemon.enable = true;

      power-profile-autoswitch.enable = true;

      services.logind.settings.Login = {
        HandleLidSwitch = "suspend-then-hibernate";
        HandlePowerKey = "hibernate";
        HandlePowerKeyLongPress = "poweroff";
      };

      # Configure systemd sleep states
      systemd.sleep.settings.Sleep = {

        HibernateDelaySec = 3600;
      };

      services.auto-cpufreq = {
        enable = false;
        settings = {
          battery = {
            governor = "Powersave";
            turbo = "never";
          };
          charger = {
            governor = "performance";
            turbo = "auto";
          };
        };
      };

      boot.extraModulePackages = [ config.boot.kernelPackages.acpi_call ];
      services.acpid.enable = true;
      services.tlp.enable = false;
    };
}
