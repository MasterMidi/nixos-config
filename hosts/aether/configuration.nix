{
  modulesPath,
  pkgs,
  ...
}:
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    (modulesPath + "/profiles/qemu-guest.nix")
    # (modulesPath + "/virtualisation/qemu-vm.nix")
  ];

  boot.loader.grub = {
    # no need to set devices, disko will add all devices that have a EF02 partition to the list already
    # devices = [ ];
    efiSupport = true;
    efiInstallAsRemovable = true;
  };
  system.stateVersion = "24.11";

  networking = {
    hostName = "aether";
    useDHCP = true;
    useNetworkd = true;
    networkmanager.enable = false;

    # Hetzner routes the 2a01:4f8:c17:3c6f::/64 primary IPv6 to this
    # server. Use the canonical ::1 host address statically (not SLAAC)
    # so the AAAA records, the PTR, and Stalwart's outbound source all
    # agree on one address. IPv4 stays on DHCP; Hetzner's IPv6 gateway
    # for cloud servers is the link-local fe80::1.
    interfaces.enp1s0 = {
      # Keep the Hetzner IPv4 address via DHCP; only IPv6 is static.
      useDHCP = true;
      ipv6.addresses = [
        {
          address = "2a01:4f8:c17:3c6f::1";
          prefixLength = 64;
        }
      ];
    };
    defaultGateway6 = {
      address = "fe80::1";
      interface = "enp1s0";
    };
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  services.resolved.enable = true;

  # virtualisation.qemu.guestAgent.enable = true; # enable hetzner admin password reset
  services.qemuGuest.enable = true;

}
