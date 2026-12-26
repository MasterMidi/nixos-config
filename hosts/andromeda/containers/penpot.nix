{
  config,
  lib,
  pkgs,
  self,
  ...
}:
let
  inherit (self) inventory;
in
{

  systemd.tmpfiles.rules = [
    "d /mnt/ssd/services/penpot/data 0750 root root - -"
    "d /mnt/ssd/services/penpot/assets 0750 root root - -"
  ];

  virtualisation.oci-containers.compose.mediaserver = {
    containers = {

      # --- PostgreSQL Database ---

      penpot-postgres = {
        networking = {
          networks = [ "default" ];
          aliases = [ "penpot-postgres" ];
        };
        image = "postgres:15";
        environment = {
          POSTGRES_DB = "penpot";
          POSTGRES_USER = "penpot";
          POSTGRES_PASSWORD = "<removed-2026-12-25-security-patch>";
          POSTGRES_INITDB_ARGS = "--data-checksums";
        };
        volumes = [
          "/mnt/ssd/services/penpot/data:/var/lib/postgresql/data"
        ];
        healthcheck = {
          cmd = [
            "pg_isready"
            "-U"
            "penpot"
          ];
          interval = "10s";
          timeout = "5s";
          retries = 5;
          startPeriod = "5s";
        };
      };

      # --- Redis    ---

      penpot-redis = {
        image = "redis:7.2";
        networking = {
          networks = [ "default" ];
          aliases = [ "penpot-redis" ];
        };
        healthcheck = {

          cmd = [
            "sh"
            "-c"
            "redis-cli ping | grep PONG"
          ];
          interval = "2s";
          timeout = "3s";
          retries = 5;
          startPeriod = "3s";
        };
      };

      penpot-backend = {
        image = "penpotapp/backend:latest";
        networking = {
          networks = [ "default" ];
          aliases = [ "penpot-backend" ];
        };
        dependsOn = [
          "penpot-postgres"
          "penpot-redis"
        ];
        environment = {

          # enable-smtp: Required for sending invitations.

          PENPOT_FLAGS =
            [
              "enable-smtp"
              "enable-log-emails"
              "enable-prepl-server"
              "enable-login-with-oidc"
              "enable-oidc-registration"
            ]
            |> builtins.concatStringsSep " ";

          PENPOT_HTTP_SERVER_MAX_BODY_SIZE = "31457280";

          PENPOT_HTTP_SERVER_MAX_MULTIPART_BODY_SIZE = "367001600";

          PENPOT_PUBLIC_URI = "https://${inventory.domains.services.penpot.fqdn}";

          PENPOT_SECRET_KEY = "<removed-2026-12-25-security-patch>";

          PENPOT_DATABASE_URI = "postgresql://penpot-postgres/penpot";
          PENPOT_DATABASE_USERNAME = "penpot";
          PENPOT_DATABASE_PASSWORD = "<removed-2026-12-25-security-patch>"; # Must match the postgres service

          # --- Redis Connection ---
          PENPOT_REDIS_URI = "redis://penpot-redis/0";

          PENPOT_ASSETS_STORAGE_BACKEND = "assets-fs";
          PENPOT_STORAGE_ASSETS_FS_DIRECTORY = "/opt/data/assets";

          PENPOT_OIDC_CLIENT_ID = "346a3181-c9a4-4874-88e5-c9a51753e471";
          PENPOT_OIDC_CLIENT_SECRET = "<removed-2026-12-25-security-patch>";
          PENPOT_OIDC_BASE_URI = "https://${inventory.domains.services.oidc.fqdn}";

          PENPOT_SMTP_HOST = "smtp.simply.com";
          PENPOT_SMTP_PORT = "587";
          PENPOT_SMTP_USERNAME = "${inventory.meta.email.personal}";
          PENPOT_SMTP_PASSWORD = "<removed-2026-12-25-security-patch>";
          PENPOT_SMTP_TLS = "true";
          PENPOT_SMTP_SSL = "false";
          PENPOT_SMTP_DEFAULT_FROM = "${inventory.meta.email.personal}";
          PENPOT_SMTP_DEFAULT_REPLY_TO = "${inventory.meta.email.personal}";

          PENPOT_TELEMETRY_ENABLED = "true";
        };
        volumes = [
          "/mnt/ssd/services/penpot/assets:/opt/data/assets:rw"
        ];
      };

      penpot-exporter = {
        image = "penpotapp/exporter:latest";
        networking = {
          networks = [ "default" ];
          aliases = [ "penpot-exporter" ];
        };
        dependsOn = [ "penpot-redis" ];
        environment = {

          PENPOT_PUBLIC_URI = "http://penpot-frontend:8080";
          PENPOT_REDIS_URI = "redis://penpot-redis/0";
        };
      };

      penpot-frontend = {
        image = "penpotapp/frontend:latest";
        networking = {
          networks = [ "default" ];
          aliases = [ "penpot-frontend" ];
          ports.webui = {
            host = 9876;
            internal = 8080;
            protocol = "tcp";
          };
        };
        dependsOn = [
          "penpot-backend"
          "penpot-exporter"
        ];
        environment = {

          PENPOT_FLAGS =
            [
              "enable-smtp"
              "enable-log-emails"
              "enable-prepl-server"
              "enable-login-with-oidc"
              "enable-oidc-registration"
            ]
            |> builtins.concatStringsSep " ";

          PENPOT_BACKEND_URI = "http://penpot-backend:6060";
          PENPOT_EXPORTER_URI = "http://penpot-exporter:6061";

          PENPOT_HTTP_SERVER_MAX_BODY_SIZE = "31457280";

          PENPOT_HTTP_SERVER_MAX_MULTIPART_BODY_SIZE = "367001600";
        };
        volumes = [
          "/mnt/ssd/services/penpot/assets:/opt/data/assets:ro"
        ];
      };
    };
  };
}
