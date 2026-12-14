{
  pkgs,
  lib,
  ...
}:
{

  system.stateVersion = "23.05";
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  time.timeZone = "Europe/Copenhagen";

  networking.networkmanager.enable = true;
  networking.useDHCP = lib.mkDefault true;
  networking.hostName = "zenith";
  services.resolved.enable = true;

  # Set kernel package
  boot.kernelPackages = pkgs.linuxPackages_zen;
  # boot.kernelPackages = pkgs.linuxPackages_xanmod_latest;
  # boot.kernelPackages = pkgs.linuxKernel.packages.linux_lqx;
  # boot.kernelPackages = pkgs.linuxKernel.packages.linux_zen;

  boot.loader.systemd-boot = {
    enable = true;
    editor = false;
    configurationLimit = 5;
  };
  # boot.loader.refind = {

  #   theme = pkgs.refindTheme.refind-minimal;

  #     dont_scan_dirs = "EFI/nixos,EFI/systemd,EFI/BOOT";
  #     # dont_scan_dirs = ["EFI/nixos" "EFI/systemd" "EFI/BOOT"];

  services.logind.settings.Login = {
    HandlePowerKey = "suspend";
  };

  systemd.targets = {
    sleep.enable = true;
    suspend.enable = true;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  hardware = {
    cpu.amd.updateMicrocode = true;
    enableRedistributableFirmware = true;
    enableAllFirmware = true;
  };

  boot.kernelModules = [ "coretemp" ];
  boot.kernelParams = [ "amd_pstate=active" ];
  powerManagement = {
    powertop.enable = false;
    cpuFreqGovernor = "schedutil";
  };

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  programs.appimage = {
    enable = true;
    binfmt = true;
  };
}
