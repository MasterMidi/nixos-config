{ self, ... }:
{
  imports = [ self.modules.nixos.vfio ];
  # Enable the KVM hypervisor
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModprobeConfig = "options kvm_amd nested=1";

  virtualisation.libvirtd.enable = true;
  users.users.michael.extraGroups = [ "libvirtd" ];

  programs.virt-manager.enable = true;
}
