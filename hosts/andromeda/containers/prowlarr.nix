{ config, self, ... }:
let
  inherit (self) inventory;
in
{
  services.cloudflared.tunnels.andromeda.ingress = {
    "${inventory.domains.services.prowlarr.fqdn}" =
      "http://localhost:${toString config.virtualisation.oci-containers.compose.mediaserver.containers.traefik.networking.ports.local.host}";
  };

  services.resolved.enable = true; # Needed for mullvad to work: https://discourse.nixos.org/t/connected-to-mullvadvpn-but-no-internet-connection/35803/8

  virtualisation.oci-containers.compose.mediaserver = {
    containers = {
      prowlarr = rec {
        image = "ghcr.io/hotio/prowlarr:nightly";
        autoUpdate = "registry";
        networking = {
          networks = [ "default" ];
          aliases = [ "prowlarr" ];
          ports = {
            webui = {
              host = 9090;
              internal = 9696;
            };
          };
        };
        environment = {
          PGID = builtins.toString config.users.groups.users.gid;
          PUID = "1000";
          TZ = config.time.timeZone;
        };
        volumes = [
          "/mnt/ssd/services/prowlarr/config:/config:rw"
        ];
        capabilities = [ "NET_ADMIN" ];
        devices = [ "/dev/net/tun" ];
        extraOptions = [
          "--sysctl=net.ipv4.conf.all.src_valid_mark=1"
        ];
      };

      flaresolverr = {
        image = "ghcr.io/flaresolverr/flaresolverr:latest";
        autoUpdate = "registry";
        networking = {
          networks = [ "default" ];
          aliases = [ "flaresolverr" ];
          ports = {

            webui = {
              host = 8191;
              internal = 8191;
            };
          };
        };
        environment = {
          LOG_LEVEL = "info";
        };
      };
    };
  };

  #     url = "http://localhost:${config.virtualisation.oci-containers.compose.mediaserver.containers.radarr.networking.ports.webui.host |> builtins.toString}";

  #     apiKeyFile = config.sops.secrets.RADARR_API_KEY.path;

}
