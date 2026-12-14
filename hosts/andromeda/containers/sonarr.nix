{ config, self, ... }:
let
  inherit (self) inventory;
in
{
  services.cloudflared.tunnels.andromeda.ingress = {
    "${inventory.domains.services.sonarr.fqdn}" =
      "http://localhost:${toString config.virtualisation.oci-containers.compose.mediaserver.containers.traefik.networking.ports.local.host}";
  };

  virtualisation.oci-containers.compose.mediaserver = {
    containers = {
      sonarr = {
        image = "ghcr.io/hotio/sonarr:nightly";
        autoUpdate = "registry";
        networking = {
          networks = [ "default" ];
          aliases = [ "sonarr" ];
          ports = {
            webui = {
              host = 9040;
              internal = 8989;
              protocol = "tcp";
            };
          };
        };
        environment = {
          PGID = builtins.toString config.users.groups.users.gid;
          PUID = "1000";
          TZ = config.time.timeZone;
          UMASK = "002";
        };
        volumes = [

          "/mnt/hdd:/storage:rw"
          "/mnt/ssd/services/sonarr/config:/config:rw"
        ];

        #       autoCreate = true; # Whether to create hostPath automatically, if it doesn't exists (systemd tmpfiles). default: true

        labels = [

          "traefik.enable=true"
          "traefik.port=8989"
          "traefik.http.routers.sonarr.rule=Host(`${inventory.domains.services.sonarr.fqdn}`)"
          "traefik.http.routers.sonarr.entrypoints=local"

          "kuma.sonarr.http.name=Sonarr"
          "kuma.sonarr.http.url=https://${inventory.domains.services.sonarr.fqdn}/ping"
          "***removed***"
        ];
      };
    };
  };

  services.prometheus.exporters = {
    exportarr-sonarr = {
      enable = true;
      user = "michael";
      group = "users";
      url = "http://localhost:${
        config.virtualisation.oci-containers.compose.mediaserver.containers.sonarr.networking.ports.webui.host
        |> builtins.toString
      }";
      openFirewall = true;
      apiKeyFile = config.sops.secrets.SONARR_API_KEY.path;
      port =
        config.virtualisation.oci-containers.compose.mediaserver.containers.sonarr.networking.ports.webui.host
        + 1;
    };
  };
}
