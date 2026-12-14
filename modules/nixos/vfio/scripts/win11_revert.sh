set -x

source "/var/lib/libvirt/hooks/kvm.conf"

virsh nodedev-reattach $VIRSH_GPU_VIDEO
virsh nodedev-reattach $VIRSH_GPU_AUDIO

# Reload nvidia modules
# modprobe nvidia
# modprobe nvidia_modeset
# modprobe nvidia_uvm
# modprobe nvidia_drm

# nvidia-xconfig --query-gpu-info >/dev/null 2>&1
# echo "efi-framebuffer.0" >/sys/bus/platform/drivers/efi-framebuffer/bind

hyprctl keyword monitor "DP-3, disable"
hyprctl keyword monitor "DP-2, 3440x1440@144, 1920x0, 1"
