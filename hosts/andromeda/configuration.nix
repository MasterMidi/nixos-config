{ pkgs, config, ... }:
{

  boot.loader.systemd-boot = {
    enable = true;
    editor = false;
    configurationLimit = 2;
  };
  boot.loader.efi.canTouchEfiVariables = true;

  # Capture a kernel dump on crash to diagnose the ~6h hard-freeze that
  # corrupts Longhorn volumes (see docs/plans/andromeda-crash-investigation.md).

  boot.crashDump = {
    enable = true;
    reservedMemory = "512M";
  };
  boot.kernel.sysctl = {

    "kernel.softlockup_panic" = "1";
    "kernel.hardlockup_panic" = "1";

    "kernel.panic" = "60";
  };

  time.timeZone = "Europe/Copenhagen";

  hardware.nvidia = {
    # Modesetting is required.
    modesetting.enable = true;

    # Nvidia power management. Experimental, and can cause sleep/suspend to fail.

    powerManagement.enable = false;

    # Experimental and only works on modern Nvidia GPUs (Turing or newer).
    powerManagement.finegrained = false;

    # Use the NVidia open source kernel module (not to be confused with the

    # nvidiaSettings = false;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };

  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableAllFirmware = true;
  hardware = {
    graphics = {
      enable = true;
      enable32Bit = true;
    };
  };

  powerManagement.powertop.enable = false;
  powerManagement.cpuFreqGovernor = "schedutil";

  services.fstrim.enable = true;

  environment.systemPackages = with pkgs; [
    # From https://superuser.com/questions/168749/is-there-a-way-to-see-any-tar-progress-per-file
    (writeShellScriptBin "zip" ''
      ${pkgs.gnutar}/bin/tar cf - $1 -P | ${pkgs.pv}/bin/pv -s $(${pkgs.coreutils}/bin/du -sb $1 | ${pkgs.gawk}/bin/awk '{print $1}') | ${pkgs.gzip}/bin/gzip > $2.tar.gz
    '')

    # From https://stackoverflow.com/questions/19372373/how-to-add-progress-bar-to-a-somearchive-tar-xz-extract
    (writeShellScriptBin "uzip" ''
      ${pkgs.pv}/bin/pv $1 | ${pkgs.gnutar}/bin/tar -x
    '')
  ];

  programs.mtr.enable = true;
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "yes";
  };

  system.stateVersion = "24.05";
  networking.hostName = "andromeda";

  networking.useDHCP = false;
  networking.networkmanager.enable = true;

  services.resolved.enable = true;

  networking.firewall.allowedTCPPorts = [ 30089 ];

  services.k3s.extraFlags = [

    "--tls-san=andromeda"
    "--data-dir=/mnt/ssd/k3s"
  ];
}
