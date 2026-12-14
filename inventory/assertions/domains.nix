{ config, ... }:
let
  lib = import ../lib.nix;

  check = lib.check;

  serviceNames = builtins.attrNames config.domains.services;
  fqdnEntries = builtins.map (n: {
    name = n;
    value = config.domains.services.${n}.fqdn;
  }) serviceNames;

  dupAssertions = builtins.map (d: {
    assertion = false;
    message = "duplicate service fqdn '${d.value}' used by ${builtins.concatStringsSep " and " d.names}";
  }) (lib.dupEntries fqdnEntries);

  hasSuffix =
    suff: s:
    let
      l = builtins.stringLength s;
      fl = builtins.stringLength suff;
    in
    l >= fl && builtins.substring (l - fl) fl s == suff;

  zoneAssertions = builtins.concatLists (
    builtins.map (
      e:
      check
        (
          hasSuffix ".${config.domains.zones.primary}" e.value
          || hasSuffix ".${config.domains.zones.personal}" e.value
        )
        "domains.services.${e.name}: fqdn '${e.value}' is not inside a declared zone (${config.domains.zones.primary} / ${config.domains.zones.personal})"
    ) fqdnEntries
  );

  hostRefAssertions = builtins.concatLists (
    builtins.map (
      n:
      builtins.concatLists (
        builtins.map (
          h:
          check (h == "k8s" || builtins.hasAttr h config.hosts) "domains.services.${n}: unknown host '${h}'"
        ) config.domains.services.${n}.hosts
      )
    ) serviceNames
  );

  hostServiceAssertions = builtins.concatLists (
    builtins.map (
      hname:
      builtins.concatLists (
        builtins.map (
          s:
          check (builtins.hasAttr s config.domains.services) "hosts.${hname}.services: unknown service '${s}' (not in domains.services)"
        ) config.hosts.${hname}.services
      )
    ) (builtins.attrNames config.hosts)
  );
in
{
  config.assertions = dupAssertions ++ zoneAssertions ++ hostRefAssertions ++ hostServiceAssertions;
}
