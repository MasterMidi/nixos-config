
set -x

source "/var/lib/libvirt/hooks/kvm.conf"

hyprctl keyword monitor "DP-2, disable"
hyprctl keyword monitor "DP-3, 3440x1440@144, 1920x0, 1"

# echo efi-framebuffer.0 >/sys/bus/platform/drivers/efi-framebuffer/unbind

# # Avoid a Race condition by waiting 2 seconds. This can be calibrated to be shorter or longer if required for your system

virsh nodedev-detach $VIRSH_GPU_VIDEO
virsh nodedev-detach $VIRSH_GPU_AUDIO

# # Load VFIO Kernel Module
modprobe vfio
modprobe vfio_pci
modprobe vfio_iommu_type1
