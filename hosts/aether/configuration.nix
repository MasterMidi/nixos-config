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

  # Workaround: the pinned nixpkgs-unstable stalwart (0.16.27) fails to
  # build because aws-lc-sys 0.46 no longer accepts vanilla OpenSSL as the
  # "system" crypto library, while nixpkgs' generic cargo setup hook forces
  # AWS_LC_SYS_USE_SYSTEM=1 and the package pointed OPENSSL_DIR at OpenSSL.
  # Replicates the upstream fix (nixpkgs master): link the real aws-lc
  # package, drop the OPENSSL_* env so aws-lc-sys falls through to
  # pkg-config discovery, and use the unprefixed jemalloc feature.
  # Remove this overlay once the nixpkgs input moves past the fix.
  nixpkgs.overlays = [
    (_final: prev: {
      stalwart_0_16 = prev.stalwart_0_16.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ [ prev.pkg-config ];
        buildInputs = old.buildInputs ++ [
          prev.aws-lc
          prev.rust-jemalloc-sys-unprefixed
        ];
        env =
          (builtins.removeAttrs (old.env or { }) [
            "OPENSSL_DIR"
            "OPENSSL_LIB_DIR"
            "OPENSSL_NO_VENDOR"
          ])
          // {
            # The final fat-LTO link of the whole workspace needs more RAM
            # than the build hosts have (earlyoom SIGTERMs rustc); thin LTO
            # is nearly as fast and streams the work instead.
            CARGO_PROFILE_RELEASE_LTO = "thin";
          };
        buildFeatures = (old.buildFeatures or [ ]) ++ [
          "tikv-jemallocator/unprefixed_malloc_on_supported_platforms"
        ];
      });
    })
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
