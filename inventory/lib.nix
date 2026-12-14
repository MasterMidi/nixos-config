let
  # "02" -> 2 (JSON rejects leading zeros, so strip them first)
  parseNumber =
    s:
    let
      stripped =
        if (builtins.substring 0 1 s == "0") && (builtins.stringLength s > 1) then
          builtins.substring 1 (builtins.stringLength s - 1) s
        else
          s;
    in
    builtins.fromJSON stripped;

  # "192.168.1.0" -> { value = 3232235776; } or null
  parseIPv4 =
    s:
    let
      m = builtins.match "([0-9]{1,3})\\.([0-9]{1,3})\\.([0-9]{1,3})\\.([0-9]{1,3})" s;
      octets = if m == null then [ ] else map (o: parseNumber o) m;
      valid = m != null && builtins.length octets == 4 && builtins.all (o: o >= 0 && o <= 255) octets;
    in
    if valid then
      {
        value =
          (builtins.elemAt octets 0) * 16777216
          + (builtins.elemAt octets 1) * 65536
          + (builtins.elemAt octets 2) * 256
          + (builtins.elemAt octets 3);
      }
    else
      null;

  # "10.42.0.0/16" -> { value = 170649600; prefix = 16; } or null
  parseCIDR =
    s:
    let
      m = builtins.match "([0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3})/([0-9]{1,2})" s;
      addr = if m == null then null else parseIPv4 (builtins.elemAt m 0);
      prefix = if m == null then null else parseNumber (builtins.elemAt m 1);
    in
    if m != null && addr != null && prefix >= 0 && prefix <= 32 then
      {
        value = addr.value;
        inherit prefix;
      }
    else
      null;

  pow2 = e: if e <= 0 then 1 else 2 * pow2 (e - 1);

  blockOf = addr: p: builtins.bitAnd addr (4294967296 - pow2 (32 - p));

  # "02:30" -> { hours = 2; minutes = 30; total = 150; } or null
  parseTime =
    s:
    let
      m = builtins.match "([0-9]{2}):([0-9]{2})" s;
      h = if m == null then -1 else parseNumber (builtins.elemAt m 0);
      min = if m == null then -1 else parseNumber (builtins.elemAt m 1);
    in
    if m != null && h >= 0 && h <= 23 && min >= 0 && min <= 59 then
      {
        hours = h;
        minutes = min;
        total = h * 60 + min;
      }
    else
      null;

  windowMinutes =
    window:
    let
      start = parseTime window.start;
      end = parseTime window.end;
      diff = end.total - start.total;
    in
    if diff <= 0 then diff + 24 * 60 else diff;

  # 480 -> "8h", 90 -> "90m"
  spanString =
    minutes:
    if (minutes - (minutes / 60) * 60) == 0 then
      "${toString (minutes / 60)}h"
    else
      "${toString minutes}m";

  cronFields =
    time:
    let
      t = parseTime time;
    in
    {
      minute = toString t.minutes;
      hour = toString t.hours;
    };

  isMonthly = slot: (slot.frequency or "daily") == "monthly";

  onCalendarFor = slot: if isMonthly slot then "*-*-01 ${slot.time}:00" else "*-*-* ${slot.time}:00";

  cronFor =
    slot:
    let
      f = cronFields slot.time;
    in
    if isMonthly slot then "${f.minute} ${f.hour} 1 * *" else "${f.minute} ${f.hour} * * *";
in
let
  pure = {
    inherit parseTime spanString;

    # True when a "HH:MM" time lies inside a { start; end; } window
    # (windows crossing midnight included, end exclusive).
    inWindow =
      window: time:
      let
        t = parseTime time;
        s = parseTime window.start;
        e = parseTime window.end;
      in
      if s.total <= e.total then
        t.total >= s.total && t.total < e.total
      else
        t.total >= s.total || t.total < e.total;

    inherit parseIPv4 parseCIDR;

    # True when an IPv4 address string falls inside a CIDR string
    # (false when either fails to parse; report syntax separately).
    ipInCidr =
      ip: cidr:
      let
        a = parseIPv4 ip;
        c = parseCIDR cidr;
      in
      a != null && c != null && blockOf a.value c.prefix == blockOf c.value c.prefix;

    # True when two CIDR strings share at least one address.
    cidrsOverlap =
      a: b:
      let
        ca = parseCIDR a;
        cb = parseCIDR b;
        p = if ca.prefix < cb.prefix then ca.prefix else cb.prefix;
      in
      ca != null && cb != null && blockOf ca.value p == blockOf cb.value p;

    # One { assertion, message } record per call, concatenable into a
    # module's config.assertions; inventory/default.nix filters the failing
    # records and throws once over all their messages.
    check = cond: msg: [
      {
        assertion = cond;
        message = msg;
      }
    ];

    # [{ name; value }] -> [{ value; names = [ <all names with that value> ] }]
    # for every value that appears more than once.
    dupEntries =
      entries:
      let
        values = builtins.foldl' (
          acc: e:
          acc
          // {
            ${e.value} = {
              inherit (e) value;
              names = (acc.${e.value}.names or [ ]) ++ [ e.name ];
            };
          }
        ) { } entries;
      in
      builtins.filter (v: builtins.length v.names > 1) (builtins.attrValues values);

    systemd = {
      # "02:30" -> "*-*-* 02:30:00"
      onCalendarDaily = time: "*-*-* ${time}:00";

      # "00:00" -> "*-*-01 00:00:00" (first day of the month)
      onCalendarMonthlyFirst = time: "*-*-01 ${time}:00";

      # Full timerConfig for one slot attrset (from maintenance.slots),
      # with the defaults from maintenance.defaults.
      slotTimer = slot: defaults: {
        OnCalendar = onCalendarFor slot;
        Persistent = defaults.persistent;
        RandomizedDelaySec = slot.jitter or defaults.jitter;
      };

      # Timer for an ad-hoc heavy service: fires at window start with a
      # uniformly randomized delay spanning the whole window, i.e. the job
      # starts somewhere inside the window. Pass a smaller jitter (e.g.
      # "15m") to only spread near the window start.
      windowTimer = window: defaults: jitter: {
        OnCalendar = "*-*-* ${window.start}:00";
        RandomizedDelaySec = if jitter == null then spanString (windowMinutes window) else jitter;
        Persistent = defaults.persistent;
      };
    };

    cron = {
      # "23:00" -> "0 23 * * *"
      daily =
        time:
        let
          f = cronFields time;
        in
        "${f.minute} ${f.hour} * * *";

      # "00:00" -> "0 0 1 * *" (first day of the month)
      monthlyFirst =
        time:
        let
          f = cronFields time;
        in
        "${f.minute} ${f.hour} 1 * *";

      slotCron = slot: cronFor slot;
    };
  };
in
pure
// {
  # Binds the maintenance sugar to a concrete maintenance attrset so
  # consumers can call e.g. lib.systemd.slotTimer "restic-vaultwarden"
  # by slot NAME; default.nix merges this over the pure helpers.
  bindMaintenance =
    maintenance:
    let
      defaults = maintenance.defaults;
    in
    {
      systemd = pure.systemd // {
        slotTimer = name: pure.systemd.slotTimer maintenance.slots.${name} defaults;
        windowTimer = jitter: pure.systemd.windowTimer maintenance.windows.nightly defaults jitter;
      };
      cron = pure.cron // {
        slotCron = name: pure.cron.slotCron maintenance.slots.${name};
      };
      inNightlyWindow = time: pure.inWindow maintenance.windows.nightly time;
    };
}
