{ pkgs, ... }:
{
  users.users.michael = {
    isNormalUser = true;

    description = "Michael Andreas Graversen";
    extraGroups = [
      "networkmanager"
      "wheel"
      "input"
      "podman"
      "docker"
      "uinput"
      "dialout"
      "media"
    ];
  };

  environment.systemPackages = with pkgs; [
    easyeffects
    gparted
    openrgb
    lact
    graphite-cursors
    onlyoffice-desktopeditors
    docker-compose
    podman-compose
    pulseaudio
    tree
    lm_sensors
    git
  ];

  services.mullvad-vpn.enable = true;
  services.resolved.enable = true;

  programs.nix-ld.enable = true;

  services.fstrim.enable = true;

  programs.mtr.enable = true;
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
    # pinentryPackage = pkgs.pinentry-gnome3;
  };
  services.dbus.packages = [ pkgs.gcr_4 ];

  services.openssh.enable = true;

  networking.firewall.allowedTCPPorts = [ 8081 ];
}
