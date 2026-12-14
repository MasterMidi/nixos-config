{ lib, ... }:
{
  options.maintenance = lib.mkOption {
    type = lib.types.submodule {
      options = {
        windows = lib.mkOption {
          description = "Maintenance windows for ad-hoc heavy services: they fire at window start plus a randomized delay spanning the window (lib.systemd.windowTimer). Windows may cross midnight; times are local (meta.timeZone).";
          type = lib.types.submodule {
            options.nightly = lib.mkOption {
              type = lib.types.submodule {
                options = {
                  start = lib.mkOption { type = lib.types.str; };
                  end = lib.mkOption { type = lib.types.str; };
                  description = lib.mkOption { type = lib.types.str; };
                };
              };
            };
          };
        };
        defaults = lib.mkOption {
          description = "Timer defaults applied to every slot and window timer (lib.systemd, lib.cron).";
          type = lib.types.submodule {
            options = {
              jitter = lib.mkOption {
                type = lib.types.str;
                description = "systemd RandomizedDelaySec spread so services sharing a slot minute never fire in lockstep.";
              };
              persistent = lib.mkOption {
                type = lib.types.bool;
                description = "systemd Persistent=: catch up after downtime instead of skipping the cycle.";
              };
            };
          };
        };
        slots = lib.mkOption {
          description = "Planned, long-running jobs with fixed staggered start times so they never herd; one named entry per job, consumed by name via lib.systemd.slotTimer and lib.cron.slotCron.";
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                time = lib.mkOption { type = lib.types.str; };
                host = lib.mkOption { type = lib.types.str; };
                frequency = lib.mkOption {
                  type = lib.types.enum [
                    "daily"
                    "monthly"
                  ];
                  default = "daily";
                  description = "daily fires every day at slot.time, monthly on the first day of the month; the timer and cron helpers know only these two, so anything else would silently schedule as daily.";
                };
              };
            }
          );
        };
      };
    };
  };
}
