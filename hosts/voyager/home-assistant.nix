{
  config,
  pkgs,
  lib,
  ...
}:
{
  # 2. Open Firewall for HA (8123), OTBR Web (8081), and mDNS (5353)
  networking.firewall.allowedTCPPorts = [
    8123
    8081
    8080

  ];
  networking.firewall.allowedUDPPorts = [ 5353 ];

  # 3. CRITICAL: Enable IPv6 Forwarding (Required for Thread routing)
  boot.kernel.sysctl = {

    "net.ipv6.conf.enu1u1.accept_ra" = 2;
    "net.ipv6.conf.enu1u1.accept_ra_rt_info_max_plen" = 64;

    "net.ipv6.conf.all.forwarding" = 1;

    "net.ipv4.conf.all.forwarding" = 1;
  };

  services.k3s = {

    extraFlags = [
      "--node-ip=192.168.1.120"
      "--flannel-iface=enu1u1" # Replace with your WiFi interface name
      "--disable-network-policy"

      "--disable=servicelb"
      "--disable=metrics-server"
      "--disable-network-policy"
    ];
  };

  boot.kernelModules = [
    "br_netfilter"
    "iptable_nat"
    "iptable_filter"
    "iptable_mangle"
    "xt_NAT"
    "ipt_MASQUERADE"
    "ip6_tables"
    "ip6table_filter"
    "ip6table_nat"
    "ip6table_mangle"
    "tun"
  ];

  networking.firewall.checkReversePath = "loose";

  networking.nat.enable = true;
  networking.nat.externalInterface = "enu1u1";

  # 3. Enable legacy iptables compatibility (OTBR relies on this)
  networking.nftables.enable = false; # Ensure we aren't "nftables only"
  networking.firewall.enable = true;

  # boot.kernelPackages = lib.mkForce pkgs.linuxPackages;

  # This forces NixOS to include all legacy iptables/NAT modules in the build.
  virtualisation.docker.enable = true;
}
