{
  config,
  lib,
  pkgs,
  self,
  ...
}:
let
  inherit (self) inventory;

  # Enterprise-compiled build, without a license key: identical to Community
  # while unlicensed (upstream ships the same binary for both editions), but
  # the store format matches the enterprise stalwart-migrate build that
  # filled this store, and a later Enterprise subscription is only a license
  # key in the Enterprise settings object - no rebuild, no data migration.
  # nixpkgs has no v1 enterprise attribute (stalwart-enterprise is 0.15), so
  # build it via the package parameter. The enterprise feature list deviates
  # from stock, so nothing substitutes it: the workspace profile
  # (codegen-units=1 + LTO) OOMs modest hosts, hence the profile overrides.
  # Build once per pin on the largest host; ncps serves the fleet.
  package = (pkgs.stalwart_1.override { stalwartEnterprise = true; }).overrideAttrs (old: {
    env = (old.env or { }) // {
      CARGO_PROFILE_RELEASE_LTO = "thin";
      CARGO_PROFILE_RELEASE_CODEGEN_UNITS = 16;
    };
  });
  dataDir = "/var/lib/stalwart";
  user = "stalwart";
  group = "stalwart";
  # Fixed ids outside nixpkgs' static map and below its dynamic allocation

  uid = 209;
  gid = 209;
  configPath = "${dataDir}/config.json";
  planPath = "${dataDir}/settings.ndjson";

  configFile = (pkgs.formats.json { }).generate "stalwart-config.json" {
    "@type" = "RocksDb";
    path = "${dataDir}/db";
  };
  upsert = object: matchOn: value: {
    "@type" = "upsert";
    inherit object matchOn value;
  };
  update = object: value: {
    "@type" = "update";
    inherit object value;
  };
  listener = name: address: protocol: implicitTls: {
    inherit name protocol implicitTls;
    bind.${address} = true;
    useTls = protocol != "http";
  };

  # https://github.com/stalwartlabs/stalwart-migrate/blob/main/SCHEMA_CHANGES.md
  planFile = pkgs.writeText "stalwart-settings.ndjson" (
    lib.concatMapStrings (operation: builtins.toJSON operation + "\n") [
      (upsert "Domain" [ "name" ] {
        mail-domain = {
          name = "${inventory.domains.zones.primary}";
          certificateManagement."@type" = "Manual";
          dnsManagement."@type" = "Manual";
        };
      })
      (upsert "Certificate" [ "certificate" ] {
        mail-certificate = {
          certificate = {
            "@type" = "File";
            filePath = "/var/lib/acme/${inventory.domains.services.mail.fqdn}/fullchain.pem";
          };
          privateKey = {
            "@type" = "File";
            filePath = "/var/lib/acme/${inventory.domains.services.mail.fqdn}/key.pem";
          };
        };
      })
      (update "SystemSettings" {
        defaultHostname = "${inventory.domains.services.mail.fqdn}";
        defaultDomainId = "#mail-domain";
        defaultCertificateId = "#mail-certificate";
      })
      (upsert "NetworkListener" [ "name" ] {
        smtp = listener "smtp" "[::]:25" "smtp" false;
        submission = listener "submission" "[::]:587" "smtp" false;
        submissions = listener "submissions" "[::]:465" "smtp" true;
        imaptls = listener "imaptls" "[::]:993" "imap" true;

        http = listener "http" "0.0.0.0:4848" "http" false;
      })

      (update "Http" {
        clientIpSource = "xForwardedFor";
        forwardedHops = 1;
      })
      (upsert "Tracer" [ "@type" ] {
        journal = {
          "@type" = "Journal";
          enable = true;
          level = "info";
        };
      })
      (upsert "Application" [ "description" ] {
        webui = {
          description = "Stalwart Web Interface";
          enable = true;

          resourceUrl = "file://${package.webui}/webui.zip";
          urlPrefix = {
            "/admin" = true;
            "/account" = true;
          };
          unpackDirectory = "${dataDir}/webui";
        };
      })

      (update "SpamSettings" {
        spamFilterRulesUrl = "file://${package.spam-filter}/spam-filter-rules.json.gz";
      })
      (upsert "MtaConnectionStrategy" [ "name" ] {
        default = {
          name = "default";
          localIps."0".localIp = "${inventory.hosts.aether.public.ipv4}";
        };
      })
      (upsert "MtaHook" [ "url" ] {
        laya = {
          url = "http://127.0.0.1:8211/";
          stages."data" = true;
          # Mail must flow when the tagger is down: skip the hook on error
          # instead of tempfailing the message.
          tempFailOnError = false;
          timeout = 10000;
        };
      })
    ]
  );
in
{
  services.laya-mta-mailtag.enable = true;

  systemd.services.llama-laya = {
    description = "llama.cpp server for the Laya decision model (/v1/systemone API)";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      ExecStart = "${lib.getExe' pkgs.llama-cpp "llama-server"} --model ${
        pkgs.fetchurl {
          url = "https://huggingface.co/ggml-org/Laya-GGUF/resolve/main/Laya-Q8_0.gguf";
          hash = "sha256-rGpR/Xp5B7yd1h6F9+a5ifV6Y14iMqjwNF9cUcpss+o=";
        }
      } --host 127.0.0.1 --port 8210";
      Restart = "on-failure";
      RestartSec = "5s";

      DynamicUser = true;
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectHostname = true;
      ProtectProc = "invisible";
      ProcSubset = "pid";
      RemoveIPC = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = [
        "@system-service"
        "~@privileged"
      ];
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      UMask = "0077";
    };
  };

  # Manually reproduce the nixpkgs service: services.stalwart still targets

  users.groups.${group} = {
    gid = gid;
  };
  users.users.${user} = {
    isSystemUser = true;
    inherit group uid;
  };

  environment.systemPackages = [
    package
    pkgs.stalwart-cli

    # deployment started with; `prepare` must be re-run with this build

    # on the host with the most RAM (zenith) and let ncps serve the fleet.
    pkgs.stalwart-migrate-enterprise
  ];

  # Mail protocols terminate at Stalwart, not the Pangolin containers.
  networking.firewall.allowedTCPPorts = [
    25
    465
    587
    993
  ];

  networking.firewall.interfaces.podman1.allowedTCPPorts = [ 4848 ];

  security.acme = {
    acceptTerms = true;
    certs."${inventory.domains.services.mail.fqdn}" = {
      email = "${inventory.meta.email.personal}";
      dnsProvider = "cloudflare";
      # Avoid the host's caching stub when checking DNS-01 propagation.
      dnsResolver = "${builtins.head inventory.meta.dnsResolvers}:53";
      environmentFile = pkgs.writeText "stalwart-acme-cloudflare.env" ''
        CF_API_EMAIL=${inventory.meta.email.personal}
      '';
      credentialFiles.CF_API_KEY_FILE = config.sops.secrets.CLOUDFLARE_GLOBAL_API_KEY.path;
      inherit group;
      reloadServices = [ "stalwart.service" ];
    };
  };

  systemd.services.stalwart = {
    description = "Stalwart Server v1";
    wantedBy = [ "multi-user.target" ];
    requires = [ "acme-mail.mgrlab.dk.service" ];
    after = [
      "local-fs.target"
      "network.target"
      "acme-mail.mgrlab.dk.service"
    ];
    path = [ pkgs.stalwart-cli ];
    environment = {
      STALWART_HOSTNAME = "${inventory.domains.services.mail.fqdn}";
      STALWART_PUBLIC_URL = "https://${inventory.domains.services.mail.fqdn}";
      # The CLI writes its schema cache before making API requests. The system
      # user's default HOME (/var/empty) is not writable, including in preStart.
      XDG_CACHE_HOME = "${dataDir}/cache";
    };

    preStart = ''
      install -m 0600 ${configFile} ${configPath}
      install -m 0600 ${planFile} ${planPath}

      export STALWART_URL=http://127.0.0.1:18080
      export STALWART_USER=admin
      STALWART_PASSWORD=$(<"$CREDENTIALS_DIRECTORY/user_admin_password")
      export STALWART_PASSWORD
      export STALWART_RECOVERY_ADMIN="admin:$STALWART_PASSWORD"

      STALWART_RECOVERY_MODE=1 STALWART_RECOVERY_MODE_PORT=18080 \
        ${lib.getExe package} --config=${configPath} &
      recoveryPid=$!
      stopRecovery() {
        kill -INT "$recoveryPid" 2>/dev/null || true
        wait "$recoveryPid" || true
      }
      trap stopRecovery EXIT

      ready=false
      for attempt in $(seq 1 60); do
        kill -0 "$recoveryPid"
        if readinessError=$(stalwart-cli query NetworkListener --json 2>&1); then
          ready=true
          break
        fi
        sleep 1
      done
      if [ "$ready" != true ]; then
        echo "Stalwart recovery API did not become ready" >&2
        printf '%s\n' "$readinessError" >&2
        exit 1
      fi
      stalwart-cli apply --file ${planPath}
    '';

    script = ''
      export STALWART_RECOVERY_ADMIN="admin:$(<"$CREDENTIALS_DIRECTORY/user_admin_password")"
      exec ${lib.getExe package} --config=${configPath}
    '';

    serviceConfig = {
      Type = "simple";
      User = user;
      Group = group;
      StateDirectory = "stalwart";
      StateDirectoryMode = "0700";
      WorkingDirectory = dataDir;
      LoadCredential = [
        "user_admin_password:${config.sops.secrets.STALWART_ADMIN_PASSWORD.path}"
      ];
      LimitNOFILE = 65536;
      KillMode = "control-group";
      KillSignal = "SIGINT";
      Restart = "on-failure";
      RestartSec = 5;
      TimeoutStartSec = 180;
      SyslogIdentifier = "stalwart";

      AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
      CapabilityBoundingSet = [ "CAP_NET_BIND_SERVICE" ];

      # Same sandbox as the nixpkgs module, with only the v1 state writable.
      DeviceAllow = [ "" ];
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      PrivateUsers = false;
      ProcSubset = "pid";
      PrivateTmp = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectProc = "invisible";
      ProtectSystem = "strict";
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = [
        "@system-service"
        "~@privileged"
      ];
      UMask = "0077";
    };
  };
}
