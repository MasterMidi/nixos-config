{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.virtualisation.vfio;

  # AMD Radeon RX 7800 XT
  gpuIDs = [
    "1002:747e"
    "1002:ab30"
  ];
in
{
  imports = [
    ./kvmfr-options.nix
  ];

  options.virtualisation.vfio = {
    enable = lib.mkEnableOption "Configure the machine for VFIO";
    gpuIDs = lib.mkOption {
      type = lib.types.list lib.types.string;
      default = gpuIDs;
      description = "List of GPU IDs to isolate";
    };
  };

  config = lib.mkIf cfg.enable {
    boot = {
      initrd.kernelModules = [
        "kvm_amd"
        "vfio_pci"
        "vfio"
        "vfio_iommu_type1"
        "amd"
      ];

      kernelParams = [
        # enable IOMMU
        "amd_iommu=on"
        "iommu=pt"

        "kvm.ignore_msrs=1"
        "vfio-pci.disable_idle_d3=1"
      ];

      # ("vfio-pci.ids=" + lib.concatStringsSep "," gpuIDs);
    };

    hardware.opengl.enable = lib.mkForce true;
    virtualisation.spiceUSBRedirection.enable = lib.mkDefault true;

    virtualisation.libvirtd = {
      enable = true;
      onBoot = "ignore";
      onShutdown = "shutdown";

      qemu = {
        swtpm.enable = true;
        ovmf.enable = true;
        ovmf.packages = with pkgs; [ OVMFFull.fd ];

      };

      #     source "/var/lib/libvirt/hooks/kvm.conf"

      #     echo efi-framebuffer.0 > /sys/bus/platform/drivers/efi-framebuffer/unbind

      #     # Avoid a Race condition by waiting 2 seconds. This can be calibrated to be shorter or longer if required for your system

      #     modprobe -r amdgpu
      #     modprobe -r radeon

      #     # Load VFIO Kernel Module
      #     modprobe vfio
      #     modprobe vfio_pci
      #     modprobe vfio_iommu_type1

      #     source "/var/lib/libvirt/hooks/kvm.conf"

      #     # Unload vfio module
      #     modprobe -r vfio_pci
      #     modprobe -r vfio_iommu_type1
      #     modprobe -r vfio

      #     modprobe amdgpu
      #     modprobe radeon

      #     echo "efi-framebuffer.0" > /sys/bus/platform/drivers/efi-framebuffer/bind

    };
    programs.virt-manager.enable = true;
    services.spice-vdagentd.enable = true;
    environment.systemPackages = with pkgs; [
      win-virtio
      win-spice
      spice-protocol
      spice
      spice-gtk
      virt-viewer
      libvirt-glib
      libguestfs
      gnome.adwaita-icon-theme
      looking-glass-client
    ];

    systemd.services.libvirtd = {
      path =
        let
          env = pkgs.buildEnv {
            name = "qemu-hook-env";
            paths = with pkgs; [
              bash
              libvirt
              kmod
              systemd
              ripgrep
              sd
            ];
          };
        in
        [ env ];
    };

    systemd.tmpfiles.rules = [
      "L+ /var/lib/libvirt/vbios/rx7800xt-gb.rom - - - - ${./rx7800xt-gb.rom}" # vbios for the gpu

      # "L+ /var/lib/libvirt/hooks/kvm.conf - - - - ${./scripts/kvm.conf}" # hook script to enable running script for vms

      #   source "/var/lib/libvirt/hooks/kvm.conf"

      #   echo efi-framebuffer.0 > /sys/bus/platform/drivers/efi-framebuffer/unbind

      #   # Avoid a Race condition by waiting 2 seconds. This can be calibrated to be shorter or longer if required for your system

      #   # Load VFIO Kernel Module
      #   modprobe vfio
      #   modprobe vfio_pci
      #   modprobe vfio_iommu_type1

      #   source "/var/lib/libvirt/hooks/kvm.conf"

      #   # Unload vfio module
      #   modprobe -r vfio
      #   modprobe -r vfio_pci
      #   modprobe -r vfio_iommu_type1

      #   echo "efi-framebuffer.0" > /sys/bus/platform/drivers/efi-framebuffer/bind

    ];
  };
}
