{ config, ... }:
let
  lib = import ../lib.nix;

  check = lib.check;

  addresses = builtins.concatLists (
    builtins.map (
      host:
      let
        h = config.hosts.${host};
      in
      (
        if h.lanIPv4 != null then
          [
            {
              name = "hosts.${host}.lanIPv4";
              value = h.lanIPv4;
            }
          ]
        else
          [ ]
      )
      ++ (
        if h.tailscaleIPv4 != null then
          [
            {
              name = "hosts.${host}.tailscaleIPv4";
              value = h.tailscaleIPv4;
            }
          ]
        else
          [ ]
      )
      ++ (
        if h.public != null then
          [
            {
              name = "hosts.${host}.public.ipv4";
              value = h.public.ipv4;
            }
          ]
        else
          [ ]
      )
    ) (builtins.attrNames config.hosts)
  );

  syntaxAssertions = builtins.concatLists (
    builtins.map (
      a: check (lib.parseIPv4 a.value != null) "${a.name}: '${a.value}' is not a valid IPv4 address"
    ) addresses
  );

  dupAssertions = builtins.map (d: {
    assertion = false;
    message = "duplicate IPv4 address '${d.value}' used by ${builtins.concatStringsSep " and " d.names}";
  }) (lib.dupEntries addresses);

  containmentAssertions = builtins.concatLists (
    builtins.map (
      host:
      let
        h = config.hosts.${host};
      in
      (
        if h.lanIPv4 != null then
          check (lib.ipInCidr h.lanIPv4 config.networks.lan.cidr) "hosts.${host}.lanIPv4 '${h.lanIPv4}' is outside networks.lan.cidr (${config.networks.lan.cidr})"
        else
          [ ]
      )
      ++ (
        if h.tailscaleIPv4 != null then
          check (lib.ipInCidr h.tailscaleIPv4 config.networks.tailscale.cidr) "hosts.${host}.tailscaleIPv4 '${h.tailscaleIPv4}' is outside networks.tailscale.cidr (${config.networks.tailscale.cidr})"
        else
          [ ]
      )
    ) (builtins.attrNames config.hosts)
  );

  ipv6Assertions = builtins.concatLists (
    builtins.map (
      host:
      let
        h = config.hosts.${host};
      in
      if h.public == null then
        [ ]
      else
        check (
          builtins.match "[0-9a-fA-F:]+" h.public.ipv6 != null && builtins.match ".*:.*" h.public.ipv6 != null
        ) "hosts.${host}.public.ipv6: '${h.public.ipv6}' is not a valid IPv6 address"
    ) (builtins.attrNames config.hosts)
  );
in
{
  config.assertions = syntaxAssertions ++ dupAssertions ++ containmentAssertions ++ ipv6Assertions;
}
