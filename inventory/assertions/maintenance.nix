{ config, ... }:
let
  lib = import ../lib.nix;

  check = lib.check;

  window = config.maintenance.windows.nightly;

  windowAssertions =
    check (
      lib.parseTime window.start != null
    ) "maintenance.windows.nightly.start: '${window.start}' is not a valid HH:MM time"
    ++ check (
      lib.parseTime window.end != null
    ) "maintenance.windows.nightly.end: '${window.end}' is not a valid HH:MM time"
    ++ check (
      (lib.parseTime window.start == null)
      || (lib.parseTime window.end == null)
      || (lib.parseTime window.start).total != (lib.parseTime window.end).total
    ) "maintenance.windows.nightly: start and end are the same time";

  slotNames = builtins.attrNames config.maintenance.slots;

  slotTimeAssertions = builtins.concatLists (
    builtins.map (
      n:
      check (lib.parseTime config.maintenance.slots.${n}.time != null)
        "maintenance.slots.${n}.time: '${config.maintenance.slots.${n}.time}' is not a valid HH:MM time"
    ) slotNames
  );

  slotHostAssertions = builtins.concatLists (
    builtins.map (
      n:
      check (
        config.maintenance.slots.${n}.host == "k8s"
        || builtins.hasAttr config.maintenance.slots.${n}.host config.hosts
      ) "maintenance.slots.${n}.host: unknown host '${config.maintenance.slots.${n}.host}'"
    ) slotNames
  );

  slotWindowAssertions = builtins.concatLists (
    builtins.map (
      n:
      check (lib.inWindow window config.maintenance.slots.${n}.time)
        "maintenance.slots.${n}: time '${
          config.maintenance.slots.${n}.time
        }' is outside the nightly window (${window.start}-${window.end}); heavy jobs must run inside it - pick another slot"
    ) slotNames
  );

  slotCollisionAssertions =
    let
      entries = builtins.map (n: {
        name = n;
        value = "${config.maintenance.slots.${n}.host}|${config.maintenance.slots.${n}.time}|${
          config.maintenance.slots.${n}.frequency
        }";
      }) slotNames;
    in
    builtins.map (d: {
      assertion = false;
      message = "maintenance.slots: same host/time/frequency for ${builtins.concatStringsSep " and " d.names} - slots must be staggered";
    }) (lib.dupEntries entries);
in
{
  config.assertions =
    windowAssertions
    ++ slotTimeAssertions
    ++ slotHostAssertions
    ++ slotWindowAssertions
    ++ slotCollisionAssertions;
}
