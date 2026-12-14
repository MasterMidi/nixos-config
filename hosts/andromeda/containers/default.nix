{ pkgs, self, ... }:
{
  imports = [
    self.modules.nixos.compose

    ./newt.nix

    # # ./prowlarr.nix
    ./qbit

    ./searxng.nix

  ];

  boot.kernel.sysctl = {
    "fs.inotify.max_user_instances" = 8192; # fix a lot of filehandles from qbittorrent and other services simultaneously
    "fs.inotify.max_user_watches" = 524288;
  };

  environment.systemPackages = with pkgs; [
    mediainfo
    nvidia-container-toolkit
  ];

  # virtualisation.oci-containers.compose.mediaserver.containers.subgen = {
  #   image = "docker.io/mccloud/subgen:cpu";

}
