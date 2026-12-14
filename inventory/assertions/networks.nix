{ config, ... }:
let
  lib = import ../lib.nix;

  check = lib.check;

  managed = [
    {
      name = "networks.lan.cidr";
      value = config.networks.lan.cidr;
    }
    {
      name = "networks.tailscale.cidr";
      value = config.networks.tailscale.cidr;
    }
    {
      name = "networks.pangolin.cidr";
      value = config.networks.pangolin.cidr;
    }
    {
      name = "networks.k3s.podCIDR";
      value = config.networks.k3s.podCIDR;
    }
    {
      name = "networks.k3s.serviceCIDR";
      value = config.networks.k3s.serviceCIDR;
    }
  ]
  ++ builtins.map (n: {
    name = "networks.compose.${n}";
    value = config.networks.compose.${n};
  }) (builtins.attrNames config.networks.compose);

  allowedOverlaps = [
    {
      a = "networks.tailscale.cidr";
      b = "networks.pangolin.cidr";
      why = "both carve the 100.64.0.0/10 CGNAT space; pangolin's block is delegated out of the headscale pool";
    }
  ];

  pairAllowed =
    x: y:
    builtins.any (
      e: (e.a == x.name && e.b == y.name) || (e.a == y.name && e.b == x.name)
    ) allowedOverlaps;

  pairs = builtins.concatLists (
    builtins.map (
      x: builtins.map (y: { inherit x y; }) (builtins.filter (y: y.name < x.name) managed)
    ) managed
  );

  syntaxAssertions = builtins.concatLists (
    builtins.map (
      n: check (lib.parseCIDR n.value != null) "${n.name}: '${n.value}' is not a valid IPv4 CIDR"
    ) managed
  );

  overlapAssertions = builtins.concatLists (
    builtins.map (
      p:
      check (
        pairAllowed p.x p.y || !(lib.cidrsOverlap p.x.value p.y.value)
      ) "${p.x.name} (${p.x.value}) overlaps ${p.y.name} (${p.y.value})"
    ) pairs
  );

  serverHostAssertions = check (builtins.hasAttr config.networks.k3s.serverHost config.hosts) "networks.k3s.serverHost: unknown host '${config.networks.k3s.serverHost}'";
in
{
  config.assertions = syntaxAssertions ++ overlapAssertions ++ serverHostAssertions;
}
