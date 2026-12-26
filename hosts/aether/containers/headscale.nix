{
  pkgs,
  config,
  self,
  ...
}:
let
  inherit (self) inventory;
in
{
  virtualisation.oci-containers.compose.tunnel.containers = {
    headscale = {
      image = "docker.io/headscale/headscale:v0.26.1";
      networking = {
        networks = [ "default" ];
        aliases = [ "headscale" ];
      };
      commands = [ "serve" ];
      volumes = [
        "/mnt/ssd/services/headscale/config:/etc/headscale"
        "/mnt/ssd/services/headscale/lib:/var/lib/headscale"
        "/mnt/ssd/services/headscale/run:/var/run/headscale"
      ];
    };
  };

  sops.templates.HEADSCALE_CONFIG = {
    owner = config.users.users.michael.name;
    group = config.users.groups.users.name;
    restartUnits = [
      config.virtualisation.oci-containers.compose.mediaserver.containers.headscale.unitName
    ];
    file = (pkgs.formats.yaml { }).generate "config.yml" {

      server_url = "https://${inventory.domains.services.headscale.fqdn}";

      listen_addr = "127.0.0.1:8080";
      metrics_listen_addr = "127.0.0.1:9090";
      grpc_listen_addr = "127.0.0.1:50443";
      grpc_allow_insecure = false;

      noise.private_key_path = "/var/lib/headscale/noise_private.key";

      ip_prefixes = {
        v4 = "${inventory.networks.tailscale.cidr}";
        v6 = "fd7a:115c:a1e0::/48";
        allocation = "random";
      };

      derp = {

        urls = [ "https://controlplane.tailscale.com/derpmap/default" ];
        auto_update_enabled = true;
        update_frequency = "24h";

        server = {
          enabled = false;
        };
      };

      # DNS Configuration (MagicDNS)

      dns = {
        magic_dns = true;

        # IMPORTANT: This MUST be a different domain than your server_url.

        base_domain = "${inventory.domains.services.headscaleBaseDomain.fqdn}";

        override_local_dns = false;
        nameservers.global = [
          "1.1.1.1" # Cloudflare
          "1.0.0.1"
          "2606:4700:4700::1111"
          "2606:4700:4700::1001"
        ];
      };

      database = {
        type = "sqlite";
        debug = false;
        gorm = {
          prepare_stmt = true;
          parameterized_queries = true;
          skip_err_record_not_found = true;
          slow_threshold = 1000;
        };
        sqlite = {
          path = "/var/lib/headscale/db.sqlite";
          write_ahead_log = true;
          wal_autocheckpoint = 1000;
        };
      };

      log = {
        format = "text";
        level = "info";
      };

      policy = {
        mode = "database";

      };

      oidc = {

        only_start_if_oidc_is_available = true;

        issuer = "https://${inventory.domains.services.oidc.fqdn}";
        client_id = "b27dae02-d4d6-4e08-b4e6-2da567806df9";

        client_secret = "<removed-2026-12-25-security-patch>";

        scope = [
          "openid"
          "profile"
          "email"
          "groups"
        ];
        allowed_groups = [ "vpn" ];
        pkce = {
          enabled = true;
          method = "S256";
        };

      };

      logtail.enabled = false;
      randomize_client_port = false;
      ephemeral_node_inactivity_timeout = "30m";
    };
  };
}
