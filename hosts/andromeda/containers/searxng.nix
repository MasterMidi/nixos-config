{ config, self, ... }:
let
  inherit (self) inventory;
in
{
  virtualisation.oci-containers.compose.mediaserver = {
    containers = {
      searxng = {
        image = "searxng/searxng";

        networking = {
          networks = [ "default" ];
          aliases = [ "searxng" ];
          ports = {
            webui = {
              host = 4848;
              internal = 8080;
              protocol = "tcp";
            };
          };
        };
        environment = {
          INSTANCE_NAME = "searxng";
          BASE_URL = "https://${inventory.domains.services.search.fqdn}";
        };
        volumes = [
          "/mnt/ssd/services/searxng:/etc/searxng:rw"
        ];
        labels = [
          "traefik.enable=true"
          "traefik.port: 80"
          "traefik.http.routers.searxng.rule=Host(`${inventory.domains.services.search.fqdn}`)"
          "traefik.http.routers.searxng.entrypoints=local"
        ];
      };
    };
  };
}
