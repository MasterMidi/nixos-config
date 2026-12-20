# power-profiles-daemon (PPD) maps each profile on active-mode AMD p-state
# systems (like meridian) to the cpufreq governor, energy performance
# preference, core performance boost (turbo) and minimum frequency, plus the
# ACPI platform_profile. In particular PPD's power-saver profile already
# disables boost and sets EPP to "power", so this module must not write those
# sysfs files itself.

{ ... }:
{
  flake.nixosModules.power-profile-autoswitch =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    with lib;

    let
      cfg = config.power-profile-autoswitch;
    in
    {
      options.power-profile-autoswitch = {
        enable = mkEnableOption "automatic power profile switching based on battery level and AC state";

        batterySaverThreshold = mkOption {
          type = types.ints.between 0 100;
          default = 30;
          description = ''
            Battery percentage at or below which the power-saver profile is
            activated while running on battery.
          '';
        };

        batterySaverRecovery = mkOption {
          type = types.ints.between 0 100;
          default = 35;
          description = ''
            Battery percentage at which the power-saver profile is left again
            while on battery. Must be greater than `batterySaverThreshold`
            (hysteresis against profile flapping).
          '';
        };

        performanceThreshold = mkOption {
          type = types.ints.between 0 100;
          default = 50;
          description = ''
            Battery percentage at or above which the performance profile is
            activated while running on AC power.
          '';
        };

        performanceRecovery = mkOption {
          type = types.ints.between 0 100;
          default = 45;
          description = ''
            Battery percentage below which the performance profile is left
            again while on AC power. Must be less than `performanceThreshold`
            (hysteresis against profile flapping).
          '';
        };
      };

      config = mkIf cfg.enable {
        assertions = [
          {
            assertion = config.services.power-profiles-daemon.enable;
            message = ''
              power-profile-autoswitch switches profiles via powerprofilesctl and
              therefore requires services.power-profiles-daemon.enable.
            '';
          }
          {
            assertion = cfg.batterySaverRecovery > cfg.batterySaverThreshold;
            message = ''
              power-profile-autoswitch.batterySaverRecovery must be greater than
              batterySaverThreshold to provide hysteresis.
            '';
          }
          {
            assertion = cfg.performanceRecovery < cfg.performanceThreshold;
            message = ''
              power-profile-autoswitch.performanceRecovery must be less than
              performanceThreshold to provide hysteresis.
            '';
          }
        ];

        systemd.services.power-profile-autoswitch = {
          description = "Switch power-profiles-daemon profile based on battery level and AC state";

          # PPD must be running so powerprofilesctl can reach it over D-Bus.
          wants = [ "power-profiles-daemon.service" ];
          after = [ "power-profiles-daemon.service" ];

          serviceConfig = {
            Type = "oneshot";
            StateDirectory = "power-profile-autoswitch";
          };

          path = [
            pkgs.coreutils
            pkgs.gnugrep
            config.services.power-profiles-daemon.package
          ];

          enableStrictShellChecks = true;

          script = ''
            set -euo pipefail

            saverEnter=${toString cfg.batterySaverThreshold}
            saverLeave=${toString cfg.batterySaverRecovery}
            perfEnter=${toString cfg.performanceThreshold}
            perfLeave=${toString cfg.performanceRecovery}

            # sysfs and stateDir are overridable for testing; systemd sets
            # STATE_DIRECTORY from the StateDirectory service setting.
            sysfs=''${POWER_AUTOSWITCH_SYSFS:-/sys}
            stateDir=''${STATE_DIRECTORY:-/var/lib/power-profile-autoswitch}

            batType=$(grep -l '^Battery$' "$sysfs"/class/power_supply/*/type 2>/dev/null | head -n 1 || true)
            acType=$(grep -l '^Mains$' "$sysfs"/class/power_supply/*/type 2>/dev/null | head -n 1 || true)
            if [ -z "$batType" ] || [ -z "$acType" ]; then
              echo "power-profile-autoswitch: no battery or AC adapter found, nothing to do"
              exit 0
            fi
            bat=$(dirname "$batType")
            ac=$(dirname "$acType")

            capacity=$(cat "$bat/capacity")
            online=$(cat "$ac/online")

            stateFile=$stateDir/target
            prev=""
            if [ -f "$stateFile" ]; then
              prev=$(cat "$stateFile")
            fi

            if [ "$online" = "1" ]; then
              if [ "$prev" = "performance" ]; then
                target=performance
                if [ "$capacity" -lt "$perfLeave" ]; then target=balanced; fi
              else
                target=balanced
                if [ "$capacity" -ge "$perfEnter" ]; then target=performance; fi
              fi
            else
              if [ "$prev" = "power-saver" ]; then
                target=power-saver
                if [ "$capacity" -ge "$saverLeave" ]; then target=balanced; fi
              else
                target=balanced
                if [ "$capacity" -le "$saverEnter" ]; then target=power-saver; fi
              fi
            fi

            if [ "$target" != "$prev" ]; then
              powerprofilesctl set "$target"
              mkdir -p "$stateDir"
              echo "$target" > "$stateFile"
              echo "power-profile-autoswitch: profile -> $target (on-ac=$online capacity=$capacity%)"
            fi
          '';
        };

        # Safety net: re-evaluate periodically in case no uevent fires (some
        # firmware does not emit change events for battery capacity updates).
        systemd.timers.power-profile-autoswitch = {
          description = "Periodic re-evaluation of the automatic power profile";
          timerConfig = {
            Unit = "power-profile-autoswitch.service";
            OnBootSec = "2min";
            OnCalendar = "*:0/2";
          };
          wantedBy = [ "timers.target" ];
        };

        # Verified on meridian: SYSTEMD_WANTS fires the service on
        # power_supply change events (requires the "systemd" tag).
        services.udev.extraRules = ''
          SUBSYSTEM=="power_supply", ACTION=="change", TAG+="systemd", ENV{SYSTEMD_WANTS}+="power-profile-autoswitch.service"
        '';
      };
    };
}
