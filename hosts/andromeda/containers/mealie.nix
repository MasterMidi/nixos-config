{
  config,
  self,
  ...
}:
let
  inherit (self) inventory;
in
{
  virtualisation.oci-containers.compose.mediaserver = {
    networks.mealie = {
      subnets = [ (inventory.networks.compose.mealie) ];
      gateways = [ "10.89.50.1" ];
    };
    containers = {
      mealie = {
        image = "ghcr.io/mealie-recipes/mealie:nightly";

        user = "1000";
        group = "1000";
        environment = {
          TZ = config.time.timeZone;
          BASE_URL = "https://${inventory.domains.services.mealie.fqdn}";
          MAX_WORKERS = "1";
          WEB_CONCURRENCY = "1";
          ALLOW_SIGNUP = "true";
          ALLOW_PASSWORD_LOGIN = "false";

          DB_ENGINE = "postgres";
          POSTGRES_DB = "mealie";
          POSTGRES_PASSWORD = "<removed-2026-12-25-security-patch>";
          POSTGRES_PORT = "5432";
          POSTGRES_SERVER = "postgres"; # This works due to the network alias of the postgres container.
          POSTGRES_USER = "mealie";

          OIDC_AUTH_ENABLED = "True";
          OIDC_SIGNUP_ENABLED = "True";
          OIDC_CONFIGURATION_URL = "https://${inventory.domains.services.oidc.fqdn}/.well-known/openid-configuration";
          OIDC_CLIENT_ID = "a4603e9d-fb60-439e-b545-8e6db4cac96e";
          OIDC_ADMIN_GROUP = "admin";
          OIDC_PROVIDER_NAME = "Pocket ID";
          OIDC_SCOPES_OVERRIDE = "openid profile email groups";
          OIDC_REMEMBER_ME = "True";
          OIDC_USER_GROUP = "everyone";
          OIDC_AUTO_REDIRECT = "True";

          OPENAI_BASE_URL = "http://zenith:11434";
          OPENAI_API_KEY = "<removed-2026-12-25-security-patch>";
          OPENAI_MODEL = "gemma3:12b";
        };
        secrets.env = {
          OIDC_CLIENT_SECRET.path = config.sops.secrets.MEALIE_OIDC_CLIENT_SECRET.path;
        };
        volumes = [

          "/mnt/ssd/mealie/config:/app/data:rw"
        ];
        dependsOn = [
          "mealie-postgres"
        ];
        networking = {

          networks = [ "default" ];

          aliases = [ "mealie" ];
          # Structured port mapping.
          ports = {
            # The key 'http' is just a descriptive name for the port mapping.
            http = {
              host = 9925;
              internal = 9000;
              protocol = "tcp";
            };
          };
        };
        extraOptions = [
          "--memory=1048576000b"

        ];
      };

      mealie-postgres = {
        image = "postgres:15";
        environment = {
          POSTGRES_PASSWORD = "<removed-2026-12-25-security-patch>";
          POSTGRES_USER = "mealie";
        };
        volumes = [
          "/mnt/ssd/mealie/data:/var/lib/postgresql/data:rw"
        ];
        networking = {
          networks = [ "default" ];
          aliases = [ "postgres" ];
        };

        healthcheck = {
          cmd = [ "pg_isready" ];
          interval = "30s";
          timeout = "20s";
          retries = 3;
        };
      };
    };
  };
}
