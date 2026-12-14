{
  pkgs,
  ...
}:
{
  system.stateVersion = "23.05";

  services.printing.enable = true;

  security = {
    rtkit.enable = true;
  };

  environment.systemPackages = with pkgs; [
    onlyoffice-desktopeditors
    libsecret

    git-credential-manager
    whereami
    displaylink
    jellyfin-desktop
  ];

  services.tailscale.enable = true;

  programs = {
    seahorse.enable = true;
    dconf.enable = true;
  };

  services.gvfs.enable = true;
  programs.mtr.enable = true;
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
    # pinentryPackage = pkgs.pinentry-gnome3;
  };
  services.dbus.packages = [ pkgs.gcr_4 ];
  services.gnome.gnome-keyring.enable = true;

  qt = {
    enable = true;
    platformTheme = "qt5ct";
    style = "kvantum";
  };

  networking.hostName = "meridian";

  networking.useDHCP = false;
  networking.networkmanager.enable = true;

  services.resolved.enable = true;

  networking.firewall.allowedTCPPorts = [ 8081 ];

  boot.kernelModules = [ "kvm-amd" ];
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  virtualisation.docker.enable = true;
  virtualisation.docker.storageDriver = "overlay2";

  users.users.michael.extraGroups = [ "dialout" ];

  services.hardware.bolt.enable = true;

}
