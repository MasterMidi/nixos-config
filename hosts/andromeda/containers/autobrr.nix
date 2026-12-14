{ config, self, ... }:
let
  inherit (self) inventory;
in
{
  services.cloudflared.tunnels.andromeda.ingress = {
    "${inventory.domains.services.autobrr.fqdn}" =
      "http://localhost:${toString config.virtualisation.oci-containers.compose.mediaserver.containers.traefik.networking.ports.local.host}";
  };

  virtualisation.oci-containers.compose.mediaserver = {
    containers = {
      autobrr = rec {
        image = "ghcr.io/autobrr/autobrr:latest";
        autoUpdate = "registry";

        networking = {
          networks = [ "default" ];
          aliases = [ "autobrr" ];
          ports = {
            webui = {
              host = 7474;
              internal = 7474;
            };
          };
        };
        environment = {
          TZ = config.time.timeZone;
        };
        volumes = [
          "/mnt/ssd/services/autobrr/config:/config"
        ];
        labels = [
          "traefik.enable=true"
          "traefik.http.routers.autobrr.rule=Host(`${inventory.domains.services.autobrr.fqdn}`)"
          "traefik.http.routers.autobrr.entrypoints=local"

          "traefik.http.routers.autobrr.service=autobrr"
          "traefik.http.services.autobrr.loadbalancer.server.port=${toString networking.ports.webui.internal}"

          "kuma.autobrr.http.name=Autobrr"
          "kuma.autobrr.http.url=https://${inventory.domains.services.autobrr.fqdn}/health"
        ];
      };
    };
  };
}
