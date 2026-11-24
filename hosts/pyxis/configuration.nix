{
  lib,
  pkgs,
  ...
}:

# Pyxis - a rescue live USB. The upstream graphical installation base this
# host builds on already provides: the `nixos` user (wheel, passwordless sudo,
# console autologin), sshd, NetworkManager + nmtui, gparted, firefox, git,
# nixos-install tools with a bundled nixpkgs channel and memtest86+ in the
# boot menu. `system.stateVersion` is set by that base to the current release.
{
  networking.hostName = "pyxis";

  # Match the rest of the fleet
  console.keyMap = "dk-latin1";
  i18n.defaultLocale = "en_DK.UTF-8";

  # Branded into the ISO file name and volume ID: nixos-pyxis-*.iso
  isoImage.edition = "pyxis";

  # The live user's password is literally EMPTY (`initialHashedPassword = ""`
  # from the installation base): at the LightDM greeter, select/type `nixos`
  # and just press Enter. Null passwords require PAM `nullok`, which the
  # `login` stack already gets via `programs.shadow`; set it explicitly anyway
  # so greeter logins keep working even if that upstream default ever
  # disappears. Consoles are unaffected either way (getty autologin).
  security.pam.services.login.allowNullPassword = true;

  # Light graphical rescue desktop
  services.xserver = {
    desktopManager.xfce.enable = true;
    displayManager.lightdm.enable = true;
  };

  services.displayManager.autoLogin = {
    enable = true;
    user = "nixos";
  };

  # Remote rescue: sshd is already enabled by the installation base. Embed the
  # workstation key so headless machines are reachable over ssh immediately,
  # without first setting a password on the live system.
  users.users.nixos.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILFj+oDZwuwmlh7dx9LYlSSMBZ29ejGJ5BFVD4ILx6aN home@michael-graversen.dk"
  ];
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILFj+oDZwuwmlh7dx9LYlSSMBZ29ejGJ5BFVD4ILx6aN home@michael-graversen.dk"
  ];

  environment.systemPackages = with pkgs; [
    ## Partitioning and filesystem tools
    gnome-disk-utility
    parted
    dosfstools
    ntfs3g
    exfatprogs
    f2fs-tools
    btrfs-progs
    e2fsprogs
    xfsprogs
    jfsutils
    hfsprogs
    bcachefs-tools
    lvm2
    mdadm
    cryptsetup
    efibootmgr
    os-prober

    ## Data recovery and forensics
    testdisk # includes photorec
    ddrescue
    foremost
    sleuthkit
    nwipe # secure disk erasure

    ## Diagnostics
    smartmontools
    gsmartcontrol
    nvme-cli
    hdparm
    sdparm
    usbutils
    pciutils
    lshw
    hwinfo
    dmidecode
    inxi
    btop

    ## Networking
    nmap
    tcpdump
    mtr
    dnsutils
    ethtool
    iperf3
    socat
    magic-wormhole-rs
    tailscale # ad-hoc: start with `tailscale up` for remote rescue over the tailnet

    ## Files and archives
    p7zip
    unzip
    file
    tree
    ncdu
    duf
    pv
    chntpw # reset Windows local account passwords

    ## Shell and scripting
    helix
    neovim
    tmux
    ripgrep
    fzf
    eza
    python3
  ];
}
