{
  config,
  pkgs,
  lib,
  ...
}:
{
  # virtualisation.oci-containers.compose.mediaserver = {

  #       image = "ghcr.io/hotio/qbittorrent:release-5.0.4";

  #             protocol = "tcp";

  #             protocol = "udp";

  #         VPN_KEEP_LOCAL_DNS = "true";

  #         "${config.sops.templates.WIREGUARD_AIRVPN_CONF.path}:/config/wireguard/wg0.conf:ro"

  #         # "--add-host=${builtins.head cross-seed-public.networking.aliases}:10.89.1.100" # add cross seed hostname manually because of vpn
  #         # "--add-host=${builtins.head config.virtualisation.oci-containers.compose.mediaserver.containers.qbit-private.networking.aliases}:10.89.1.90" # add private qbit hostname manually because of vpn

  sops.templates.WIREGUARD_AIRVPN_CONF = {
    owner = config.users.users.michael.name;
    group = config.users.groups.users.name;
    restartUnits = [
      # config.virtualisation.oci-containers.compose.mediaserver.containers.qbit.unitName
      # config.virtualisation.oci-containers.compose.mediaserver.containers.qbit-private.unitName
    ];
    content = lib.generators.toINI { } {
      Interface = {
        Address = "10.142.244.184/32,fd7d:76ee:e68f:a993:77f5:2a70:242b:6a1a/128";
        PrivateKey = config.sops.placeholder.AIRVPN_WIREGUARD_PRIVATE_KEY;
        MTU = 1320;
        DNS = "10.128.0.1, fd7d:76ee:e68f:a993::1";
      };
      Peer = {
        PublicKey = "PyLCXAQT8KkM4T+dUsOQfn+Ub3pGxfGlxkIApuig+hk=";
        PresharedKey = config.sops.placeholder.AIRVPN_WIREGUARD_PRESHARED_KEY;
        Endpoint = "europe3.vpn.airdns.org:1637";
        AllowedIPs = "0.0.0.0/0,::/0";
        PersistentKeepalive = 15;
      };
    };
  };

  # Systemd service to update uptime kuma port checker based on qbit log: Detected external IP. IP: "xxx.xxx.xxx.xxx"

  # Systemd service with script to update automatic trackerlist
  # systemd.services.qbittorrent-trackers = {
  #   description = "qBittorrent Auto-Trackers Update Service";

  #   # Required services
  #   after = [ "network-online.target" "qbittorrent.service" ];
  #   requires = [ "qbittorrent.service" ];

  #     User = "qbittorrent";
  #     Group = "qbittorrent";

  # # Timer to run the service daily
  # systemd.timers.qbittorrent-trackers = {

  #   partOf = [ "qbittorrent-trackers.service" ];

  #     Unit = "qbittorrent-trackers.service";

  # Systemd service with script to update torrents with bad trackers
}
