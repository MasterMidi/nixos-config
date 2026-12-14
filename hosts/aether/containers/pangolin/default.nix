{
  pkgs,
  config,
  lib,
  ...
}:
let

  stalwartDiscoveryRule = lib.concatMapStringsSep " || " (hostname: "Host(`${hostname}`)") [
    "autoconfig.michael-graversen.dk"
    "autodiscover.michael-graversen.dk"
    "ua-auto-config.michael-graversen.dk"
    "mail.michael-graversen.dk"
  ];

  traefikConfig = (pkgs.formats.yaml { }).generate "traefik_config.yml" {
    api = {
      insecure = true;
      dashboard = true;
    };

    providers = {
      http = {
        endpoint = "http://pangolin:3001/api/v1/traefik-config";
        pollInterval = "5s";
      };
      file = {
        filename = "/etc/traefik/dynamic_config.yml";
      };
    };

    experimental = {
      plugins = {
        badger = {
          moduleName = "github.com/fosrl/badger";

          # the plugin version must be bumped manually and traefik restarted.
          version = "v1.8.0";
        };
      };
    };

    log = {
      level = "INFO";
      format = "common";
    };

    accessLog = {
      format = "common";
    };

    certificatesResolvers = {
      letsencrypt = {
        acme = {
          dnsChallenge = {
            provider = "cloudflare";
          };
          email = "home@michael-graversen.dk";
          storage = "/letsencrypt/acme.json";
          caServer = "https://acme-v02.api.letsencrypt.org/directory";
        };
      };
    };

    entryPoints = {
      web = {
        address = ":80";
        http3 = { };
        observability.accessLogs = false;
      };
      websecure = {
        address = ":443";
        http3 = { };
        observability.accessLogs = false;
        transport = {
          respondingTimeouts = {
            readTimeout = "30m";
          };
        };
        http = {
          tls = {
            certResolver = "letsencrypt";
          };
        };
      };
    };

    serversTransport = {
      insecureSkipVerify = true;
    };
  };

  traefikDynamicConfig = (pkgs.formats.yaml { }).generate "dynamic_config.yml" {
    http = {
      middlewares = {
        redirect-to-https = {
          redirectScheme = {
            scheme = "https";
          };
        };
      };

      routers = {

        stalwart-discovery-redirect = {
          rule = stalwartDiscoveryRule;
          service = "stalwart-discovery";
          entryPoints = [ "web" ];
          middlewares = [ "redirect-to-https" ];
        };

        stalwart-discovery = {
          rule = stalwartDiscoveryRule;
          service = "stalwart-discovery";
          entryPoints = [ "websecure" ];
          tls = {
            certResolver = "letsencrypt";
            domains = [
              {
                main = "michael-graversen.dk";
                sans = [ "*.michael-graversen.dk" ];
              }
            ];
          };
        };

        main-app-router-redirect = {
          rule = "Host(`tunnel.mgrlab.dk`)";
          service = "next-service";
          entryPoints = [ "web" ];
          middlewares = [ "redirect-to-https" ];
        };

        # Next.js router (handles everything except API and WebSocket paths)
        next-router = {
          rule = "Host(`tunnel.mgrlab.dk`) && !PathPrefix(`/api/v1`)";
          service = "next-service";
          entryPoints = [ "websecure" ];
          tls = {
            certResolver = "letsencrypt";
            domains = [
              {
                main = "mgrlab.dk";
                sans = [ "*.mgrlab.dk" ];
              }
            ];
          };
        };

        # API router (handles /api/v1 paths)
        api-router = {
          rule = "Host(`tunnel.mgrlab.dk`) && PathPrefix(`/api/v1`)";
          service = "api-service";
          entryPoints = [ "websecure" ];
          tls = {
            certResolver = "letsencrypt";
          };
        };

        # WebSocket router
        ws-router = {
          rule = "Host(`tunnel.mgrlab.dk`)";
          service = "api-service";
          entryPoints = [ "websecure" ];
          tls = {
            certResolver = "letsencrypt";
          };
        };
      };

      services = {
        stalwart-discovery = {
          loadBalancer.servers = [
            { url = "http://host.containers.internal:4848"; }
          ];
        };

        next-service = {
          loadBalancer = {
            servers = [
              { url = "http://pangolin:3002"; }
            ];
          };
        };

        api-service = {
          loadBalancer = {
            servers = [
              { url = "http://pangolin:3000"; } # API/WebSocket server
            ];
          };
        };
      };
    };
  };

  pangolingConfig = (pkgs.formats.yaml { }).generate "pangolin_config.yml" {
    app = {
      dashboard_url = "https://tunnel.mgrlab.dk";
      log_failed_attempts = true;
      log_level = "debug";
      save_logs = false;
    };

    server = {
      external_port = 3000;
      internal_port = 3001;
      next_port = 3002;
      internal_hostname = "pangolin";
      session_cookie_name = "p_session_token";
      resource_access_token_param = "p_token";
      resource_session_request_param = "p_session_request";
      secret = config.sops.placeholder.PANGOLIN_SERVER_SECRET;
    };

    domains = {
      mgrlab = {
        base_domain = "mgrlab.dk";
        cert_resolver = "letsencrypt";
        prefer_wildcard_cert = true;
      };
      michael-graversen = {
        base_domain = "michael-graversen.dk";
        cert_resolver = "letsencrypt";
        prefer_wildcard_cert = true;
      };
    };

    traefik = {
      http_entrypoint = "web";
      https_entrypoint = "websecure";
    };

    gerbil = {
      start_port = 51820;
      base_endpoint = "tunnel.mgrlab.dk";

      block_size = 24;
      site_block_size = 30;
      subnet_group = "100.89.137.0/20";
    };

    rate_limits = {
      global = {
        window_minutes = 1;
        max_requests = 100;
      };
    };

    flags = {
      require_email_verification = true;
      disable_signup_without_invite = true;
      disable_user_create_org = true;
      allow_raw_resources = true;

    };
  };
in
{
  virtualisation.oci-containers.compose.tunnel = {
    enable = true;

    # tunnel-default network must be recreated for this to take effect

    networks.default = {
      ipv6 = true;
    };
    containers = {
      pangolin = {
        image = "ghcr.io/fosrl/pangolin:1.26.0";
        networking = {
          networks = [ "default" ];
          aliases = [ "pangolin" ];
        };
        volumes = [
          "/containers/pangolin/config:/app/config"
          "${config.sops.templates.PANGOLIN_CONFIG.path}:/app/config/config.yml:rw"
        ];

        #     "http://localhost:3001/api/v1/"

      };
      gerbil = {
        image = "ghcr.io/fosrl/gerbil:1.6.0";
        networking = {
          networks = [ "default" ];
          aliases = [ "gerbil" ];
          ports = {
            traefikHttp = {
              host = 80;
              internal = 80;
              protocol = "tcp";
            };
            traefikHttps = {
              host = 443;
              internal = 443;
              protocol = "tcp";
            };
            wireguard = {
              host = 51820;
              internal = 51820;
              protocol = "udp";
            };

            wireguardRelay = {
              host = 21820;
              internal = 21820;
              protocol = "udp";
            };

            traefikHttpsQuic = {
              host = 443;
              internal = 443;
              protocol = "udp";
            };

          };
        };
        dependsOn = [ "pangolin" ];
        commands = [
          # Gerbil >= 1.5: --remoteConfig takes the API base URL; gerbil appends

          # --reportBandwidthTo is deprecated and ignored in gerbil >= 1.5.
          "--reachableAt=http://gerbil:3004"
          "--generateAndSaveKeyTo=/var/config/key"
          "--remoteConfig=http://pangolin:3001/api/v1/"
        ];
        volumes = [
          "/containers/pangolin/config/:/var/config"
        ];
        capabilities = [
          "NET_ADMIN"
          "SYS_MODULE"
        ];
      };
      traefik = {
        # Pangolin >= 1.25 requires traefik >= 3.6 for all load balancing

        image = "docker.io/traefik:v3.7.19";
        networking = {
          networks = [ "container:gerbil" ];
        };
        commands = [
          "--configFile=/etc/traefik/traefik_config.yml"
        ];
        volumes = [
          "${traefikConfig}:/etc/traefik/traefik_config.yml:ro"
          "${traefikDynamicConfig}:/etc/traefik/dynamic_config.yml:ro"
          "/containers/pangolin/config/letsencrypt:/letsencrypt"

          "/var/run/podman/podman.sock:/var/run/docker.sock:ro"
        ];
        environment = {
          CF_API_EMAIL = "home@michael-graversen.dk";
        };
        secrets.env.CF_API_KEY.path = config.sops.secrets.CLOUDFLARE_GLOBAL_API_KEY.path;
      };
    };
  };

  sops.templates.PANGOLIN_CONFIG = {
    restartUnits = [ config.virtualisation.oci-containers.compose.tunnel.containers.pangolin.unitName ];
    mode = "0600";
    file = pangolingConfig;
  };
}
