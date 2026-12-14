{ config, ... }:
{
  services.cloudflared.tunnels.andromeda.ingress = {
    "jellyseerr.mgrlab.dk" =
      "http://localhost:${toString config.virtualisation.oci-containers.compose.mediaserver.containers.traefik.networking.ports.local.host}";
  };

  virtualisation.oci-containers.compose.mediaserver = {
    containers = {
      jellyseerr = {

        image = "docker.io/fallenbagel/jellyseerr:preview-OIDC";
        autoUpdate = "registry";
        networking = {
          networks = [ "default" ];
          aliases = [ "jellyseerr" ];
          ports = {
            webui = {
              host = 5055;
              internal = 5055;
            };
          };
        };
        environment = {

          TZ = config.time.timeZone;
          PORT = "5055";

        };
        volumes = [
          "/mnt/ssd/services/jellyseerr/config:/app/config:rw"
        ];
      };
    };
  };
}
