{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Enterprise-compiled build, without a license key: identical to Community
  # while unlicensed (upstream ships the same binary for both editions), but
  # the store format matches the enterprise stalwart-migrate build that
  # filled this store, and a later Enterprise subscription is only a license
  # key in the Enterprise settings object — no rebuild, no data migration.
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
  # range, so stalwart-migrate can --owner the migrated store before this
  # user exists on the host (see plans/stalwart-v1-migration.md).
  uid = 209;
  gid = 209;
  configPath = "${dataDir}/config.json";
  planPath = "${dataDir}/settings.ndjson";
  # v1, like 0.16, keeps only the store definition in a local config.json;
  # every other setting lives in the registry inside the store.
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
  # v1 schema. Converted from the v0.16 plan with stalwart-migrate v1.0.8's
  # cli-plan/convert_plan.py (recommended answers) and validated against the
  # v1.2.x schema snapshot; renames: tlsImplicit->implicitTls,
  # useXForwarded->clientIpSource+forwardedHops, enabled->enable,
  # sourceIps/sourceIp->localIps/localIp.
  # https://github.com/stalwartlabs/stalwart-migrate/blob/main/SCHEMA_CHANGES.md
  planFile = pkgs.writeText "stalwart-settings.ndjson" (
    lib.concatMapStrings (operation: builtins.toJSON operation + "\n") [
      (upsert "Domain" [ "name" ] {
        mail-domain = {
          name = "mgrlab.dk";
          certificateManagement."@type" = "Manual";
          dnsManagement."@type" = "Manual";
        };
      })
      (upsert "Certificate" [ "certificate" ] {
        mail-certificate = {
          certificate = {
            "@type" = "File";
            filePath = "/var/lib/acme/mail.mgrlab.dk/fullchain.pem";
          };
          privateKey = {
            "@type" = "File";
            filePath = "/var/lib/acme/mail.mgrlab.dk/key.pem";
          };
        };
      })
      (update "SystemSettings" {
        defaultHostname = "mail.mgrlab.dk";
        defaultDomainId = "#mail-domain";
        defaultCertificateId = "#mail-certificate";
      })
      (upsert "NetworkListener" [ "name" ] {
        smtp = listener "smtp" "[::]:25" "smtp" false;
        submission = listener "submission" "[::]:587" "smtp" false;
        submissions = listener "submissions" "[::]:465" "smtp" true;
        imaptls = listener "imaptls" "[::]:993" "imap" true;
        # Local Pangolin resources reach the host over the Podman bridge.
        http = listener "http" "0.0.0.0:4848" "http" false;
      })
      # Traefik in the Pangolin stack is a single trusted proxy hop. With a
      # non-peer clientIpSource, only the podman1 firewall rule may expose
      # the http listener, or clients could spoof their address.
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
          # v1 serves only WebUI v2; webui 2.1.1 ships with stalwart_1.
          resourceUrl = "file://${package.webui}/webui.zip";
          urlPrefix = {
            "/admin" = true;
            "/account" = true;
          };
          unpackDirectory = "${dataDir}/webui";
        };
      })
      # The migrated store already holds the converted spam rules; this URL
      # matters for fresh reinstalls, which import the v1 rules release.
      (update "SpamSettings" {
        spamFilterRulesUrl = "file://${package.spam-filter}/spam-filter-rules.json.gz";
      })
      (upsert "MtaConnectionStrategy" [ "name" ] {
        default = {
          name = "default";
          # Publish IPv6 forward DNS and SPF before using the Hetzner IPv6 source.
          localIps."0".localIp = "138.199.154.23";
        };
      })
    ]
  );
in
{
  # Manually reproduce the nixpkgs service: services.stalwart still targets
  # v0.15 (TOML settings); v1, like 0.16, keeps settings in the registry.
  # See plans/stalwart-v1-migration.md for how this store was migrated from
  # /var/lib/stalwart-16, which stays untouched as the rollback fallback.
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
    # Migration tool for the v0.16 -> v1 switch; also needed for
    # verify/report/rollback afterwards (see plans/stalwart-v1-migration.md).
    # Enterprise build, matching the enterprise-compiled v1 server: the tool
    # writes a store only a server of the same edition can open, so the v1
    # migration must run with this variant. Replaces the OSS tool this
    # deployment started with; `prepare` must be re-run with this build
    # before the final run. Unfree (SELv2) and compiled from source — build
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

  # Local Pangolin's Traefik reaches 4848 via the tunnel Podman bridge only.
  networking.firewall.interfaces.podman1.allowedTCPPorts = [ 4848 ];

  security.acme = {
    acceptTerms = true;
    certs."mail.mgrlab.dk" = {
      email = "home@michael-graversen.dk";
      dnsProvider = "cloudflare";
      # Avoid the host's caching stub when checking DNS-01 propagation.
      dnsResolver = "1.1.1.1:53";
      environmentFile = pkgs.writeText "stalwart-acme-cloudflare.env" ''
        CF_API_EMAIL=home@michael-graversen.dk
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
      STALWART_HOSTNAME = "mail.mgrlab.dk";
      STALWART_PUBLIC_URL = "https://mail.mgrlab.dk";
      # The CLI writes its schema cache before making API requests. The system
      # user's default HOME (/var/empty) is not writable, including in preStart.
      XDG_CACHE_HOME = "${dataDir}/cache";
    };

    # Apply only the settings above before opening mail listeners. Recovery mode
    # binds all interfaces, so its temporary port must stay closed in the firewall.
    # Reapplying on each start preserves UI-created accounts and other settings.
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

    # The recovery admin doubles as the fallback admin; the migrated admin
    # account keeps its password. Read the password at runtime rather than
    # putting it in a Nix store file or process arguments.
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
