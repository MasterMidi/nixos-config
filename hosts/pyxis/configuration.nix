{
  lib,
  pkgs,
  ...
}:

# Pyxis - a rescue live USB. The upstream graphical installation base this

# nixos-install tools with a bundled nixpkgs channel and memtest86+ in the

{
  networking.hostName = "pyxis";

  console.keyMap = "dk-latin1";
  i18n.defaultLocale = "en_DK.UTF-8";

  isoImage.edition = "pyxis";

  # The live user's password is literally EMPTY (`initialHashedPassword = ""`

  # and just press Enter. Null passwords require PAM `nullok`, which the

  # so greeter logins keep working even if that upstream default ever

  security.pam.services.login.allowNullPassword = true;

  services.xserver = {
    desktopManager.xfce.enable = true;
    displayManager.lightdm.enable = true;
  };

  services.displayManager.autoLogin = {
    enable = true;
    user = "nixos";
  };

  # workstation key so headless machines are reachable over ssh immediately,

  users.users.nixos.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILFj+oDZwuwmlh7dx9LYlSSMBZ29ejGJ5BFVD4ILx6aN home@michael-graversen.dk"
  ];
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILFj+oDZwuwmlh7dx9LYlSSMBZ29ejGJ5BFVD4ILx6aN home@michael-graversen.dk"
  ];

  environment.systemPackages = with pkgs; [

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

    testdisk
    ddrescue
    foremost
    sleuthkit
    nwipe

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

    nmap
    tcpdump
    mtr
    dnsutils
    ethtool
    iperf3
    socat
    magic-wormhole-rs
    tailscale

    p7zip
    unzip
    file
    tree
    ncdu
    duf
    pv
    chntpw

    helix
    neovim
    tmux
    ripgrep
    fzf
    eza
    python3
  ];
}
