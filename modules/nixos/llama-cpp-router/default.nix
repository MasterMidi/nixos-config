{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.services.llama-cpp-router;

  # llama.cpp 0.8.0 preset-INI keys are CLI arg names without dashes.
  # Verified against the binary 2026-11-04 (see openspec change
  # llama-cpp-moe-zenith): booleans render/parse as true|false, numbers and
  # strings raw, section name = served model ID (GET /v1/models).
  # NOTE: Qwen4 (qwen4exp) serving needs llama.cpp >= v1.1.1 (b12977):
  # the architecture support, --ple and -ot for the n-gram table landed
  # in b12969/v1.1.1.
  modelOptions = {
    options = {
      path = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = ''
          Path to a local GGUF file to serve.
          Mutually exclusive with hfRepo/hfFile.
        '';
      };

      hfRepo = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "unsloth/Qwen3.6-35B-A3B-MTP-GGUF";
        description = ''
          Hugging Face repository to download the GGUF from
          (resolve/main revision). Mutually exclusive with path.
        '';
      };

      hfFiles = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [
          "UD-Q4_K_M/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf"
          "UD-Q4_K_M/Qwen4-35B-A3B-UD-Q4_K_M-00002-of-00002.gguf"
        ];
        description = ''
          Files to download from hfRepo into modelsDir, preserving their
          repo-relative subpaths. Split-GGUF quants have several files (the
          model plus e.g. Qwen4's per-layer n-gram table); llama.cpp finds
          sibling splits by the -NNNNN-of-NNNNN.gguf naming convention, so
          all files must sit next to each other in modelsDir. The first
          entry is the file the preset INI points at. Mutually exclusive
          with path.
        '';
      };

      contextSize = lib.mkOption {
        type = lib.types.int;
        default = 262144;
        description = "Context window (total across parallel slots).";
      };

      nGpuLayers = lib.mkOption {
        type = lib.types.oneOf [
          lib.types.str
          lib.types.int
        ];
        default = "all";
        description = "GPU layer count (\"all\" or a number).";
      };

      nCpuMoe = lib.mkOption {
        type = lib.types.int;
        default = 30;
        description = "Number of leading MoE expert layers to keep in system RAM.";
      };

      flashAttn = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable flash attention.";
      };

      cacheTypeK = lib.mkOption {
        type = lib.types.str;
        default = "q8_0";
        description = "KV cache type for K.";
      };

      cacheTypeV = lib.mkOption {
        type = lib.types.str;
        default = "q4_0";
        description = "KV cache type for V.";
      };

      batchSize = lib.mkOption {
        type = lib.types.int;
        default = 2048;
        description = "Logical batch size (-b).";
      };

      ubatchSize = lib.mkOption {
        type = lib.types.int;
        default = 512;
        description = "Physical batch size (-ub).";
      };

      loadMode = lib.mkOption {
        type = lib.types.str;
        default = "none";
        description = "Load mode (--load-mode); \"none\" avoids mmap page-cache double counting.";
      };

      specType = lib.mkOption {
        type = lib.types.str;
        default = "draft-mtp";
        description = ''
          Speculative decoding type. Empty string disables speculation.
          "draft-mtp" requires a GGUF with NextN/MTP tensors.
        '';
      };

      specDraftNMax = lib.mkOption {
        type = lib.types.int;
        default = 3;
        description = "Maximum draft tokens for speculative decoding.";
      };

      reasoning = lib.mkOption {
        type = lib.types.enum [
          "on"
          "off"
          "auto"
        ];
        default = "off";
        description = "Reasoning/thinking budget control.";
      };

      jinja = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Use the model's embedded chat template (--jinja).";
      };

      parallel = lib.mkOption {
        type = lib.types.int;
        default = 1;
        description = ''
          Number of parallel slots; contextSize is divided across slots
          (2 = two contextSize/2-token slots).
        '';
      };

      loadOnStartup = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Load the model at startup instead of on first request.";
      };

      extraSettings = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.oneOf [
            lib.types.str
            lib.types.int
            lib.types.float
            lib.types.bool
          ]
        );
        default = { };
        description = "Additional raw INI keys (CLI arg names without dashes) for this model's preset section.";
      };
    };
  };

  modelPath =
    name: m:
    if m.path != null then toString m.path else "${toString cfg.modelsDir}/${lib.head m.hfFiles}";

  # One INI section per model; the section name is the served model ID.
  iniSections = lib.mapAttrs (
    name: m:
    {
      model = modelPath name m;
      "ctx-size" = m.contextSize;
      "n-gpu-layers" = m.nGpuLayers;
      "n-cpu-moe" = m.nCpuMoe;
      "flash-attn" = m.flashAttn;
      "cache-type-k" = m.cacheTypeK;
      "cache-type-v" = m.cacheTypeV;
      b = m.batchSize;
      ub = m.ubatchSize;
      "load-mode" = m.loadMode;
      reasoning = m.reasoning;
      jinja = m.jinja;
      np = m.parallel;
      "load-on-startup" = m.loadOnStartup;
    }
    // (lib.optionalAttrs (m.specType != "") {
      "spec-type" = m.specType;
      "spec-draft-n-max" = m.specDraftNMax;
    })
    // m.extraSettings
  ) cfg.models;

  modelsIni = pkgs.writeText "llama-cpp-router-models.ini" (lib.generators.toINI { } iniSections);

  hfModels = lib.filter (m: m.hfRepo != null) (lib.attrValues cfg.models);

  downloadScript = pkgs.writeShellScript "llama-cpp-router-download.sh" (
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: m:
        lib.optionalString (m.hfRepo != null) (
          lib.concatMapStringsSep "\n" (file: ''
            dest="${toString cfg.modelsDir}/${file}"
            url="https://huggingface.co/${m.hfRepo}/resolve/main/${file}"
            if [ -f "$dest" ]; then
              echo "llama-cpp-router: model '${name}' file already present: $dest"
            else
              echo "llama-cpp-router: downloading model '${name}' file from $url"
              mkdir -p "$(dirname "$dest")"
              ${lib.getExe pkgs.curl} -fL -C - --retry 5 --retry-delay 10 -o "$dest" "$url"
            fi
          '') m.hfFiles
        )
      ) cfg.models
    )
  );

  # Router flags only — every model flag lives in the preset INI so that
  # llama.cpp's precedence (CLI > section > [*]) is not distorted.
  routerArgs = [
    (lib.getExe' cfg.package "llama-server")
    "--models-dir"
    (toString cfg.modelsDir)
    "--models-preset"
    modelsIni
    "--models-max"
    (toString cfg.modelsMax)
    "--models-memory-margin"
    (toString cfg.modelsMemoryMargin)
    "--host"
    cfg.host
    "--port"
    (toString cfg.port)
  ]
  ++ cfg.extraFlags;

  # A modelsDir/stateDir under /home requires ProtectHome=read-only instead of
  # the default true: with `true`, systemd masks all of /home before
  # ReadWritePaths= is applied, so even allow-listed paths are unreachable
  # (the unit dies at CHDIR, status 200/CHDIR — verified on-systemd 2026-12-07,
  # cf. nixpkgs#357604). read-only lets ReadWritePaths= punch the hole; the
  # service can then read (but not write) the rest of /home.
  protectHome =
    if
      lib.any (p: lib.hasPrefix "/home" (toString p)) [
        cfg.stateDir
        cfg.modelsDir
      ]
    then
      "read-only"
    else
      true;
in
{
  options.services.llama-cpp-router = {
    enable = lib.mkEnableOption "llama.cpp inference server (router mode)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.llama-cpp;
      description = "llama.cpp package to use.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "llama";
      description = "User to run llama-server and the model download as.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = cfg.user;
      defaultText = "config.services.llama-cpp-router.user";
      description = "Group to run llama-server and the model download as.";
    };

    manageUser = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Create the user/group declaratively. Set to false to run the
        service as an existing user (e.g. a real login user, with the
        model cache in their home) — in that case the user/group must
        already exist and have access to the GPU devices (video/render
        groups).
      '';
    };

    stateDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/llama-cpp-router";
      description = "Service state directory.";
    };

    modelsDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/cache/llama-cpp-router";
      description = ''
        Model cache directory (the system-level equivalent of llama.cpp's
        user-level ~/.cache/llama.cpp); also exported as LLAMA_CACHE.
      '';
    };

    modelsMax = lib.mkOption {
      type = lib.types.ints.positive;
      default = 1;
      description = "Maximum number of loaded models (LRU eviction above this).";
    };

    modelsMemoryMargin = lib.mkOption {
      type = lib.types.int;
      default = 2048;
      description = "Device-memory margin in MiB; LRU-unload models until a new one fits.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Listen address.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8080;
      description = "Listen port.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open the firewall for the listen port.";
    };

    openFirewallInterface = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Restrict the opened firewall port to this interface (e.g. \"tailscale0\").";
    };

    extraFlags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional router-level arguments to llama-server (one argument per element).";
    };

    models = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule modelOptions);
      default = { };
      description = ''
        Models to serve. Each attribute renders as one preset-INI section;
        the attribute name is the model ID listed by GET /v1/models and the
        "model" field requests route on.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.models != { };
        message = "services.llama-cpp-router: at least one entry in models is required";
      }
    ]
    ++ lib.mapAttrsToList (name: m: {
      assertion =
        if m.path != null then
          m.hfRepo == null && m.hfFiles == [ ]
        else
          m.hfRepo != null && m.hfFiles != [ ];
      message = "services.llama-cpp-router.models.\"${name}\": set either path or hfRepo + hfFiles";
    }) cfg.models;

    users.users = lib.mkIf cfg.manageUser {
      ${cfg.user} = {
        description = "llama.cpp inference service user";
        isSystemUser = true;
        group = cfg.group;
        home = toString cfg.stateDir;
        createHome = false;
        # /dev/kfd -> render, /dev/dri/card* -> video, /dev/dri/renderD* -> render
        # (systemd 262 50-udev-default.rules)
        extraGroups = [
          "video"
          "render"
        ];
      };
    };
    users.groups = lib.mkIf cfg.manageUser { ${cfg.group} = { }; };

    systemd.tmpfiles.rules = [
      "d ${toString cfg.stateDir} 0750 ${cfg.user} ${cfg.group} -"
      "d ${toString cfg.modelsDir} 0750 ${cfg.user} ${cfg.group} -"
    ];

    systemd.services.llama-cpp-router-download = lib.mkIf (hfModels != [ ]) {
      description = "llama.cpp model downloader";
      after = [
        "network-online.target"
      ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        User = cfg.user;
        Group = cfg.group;
        ExecStart = downloadScript;
        # First download of a large GGUF can take hours on a slow link.
        TimeoutStartSec = "4h";
        ProtectSystem = "strict";
        ProtectHome = protectHome;
        PrivateTmp = true;
        ReadWritePaths = [ (toString cfg.modelsDir) ];
      };
    };

    systemd.services.llama-cpp-router = {
      description = "llama.cpp inference server (router mode)";
      after = [
        "network-online.target"
      ]
      ++ lib.optional (hfModels != [ ]) "llama-cpp-router-download.service";
      wants = [ "network-online.target" ];
      requires = lib.optional (hfModels != [ ]) "llama-cpp-router-download.service";
      wantedBy = [ "multi-user.target" ];
      environment.LLAMA_CACHE = toString cfg.modelsDir;
      serviceConfig = {
        User = cfg.user;
        Group = cfg.group;
        ExecStart = lib.concatStringsSep " " (map lib.escapeShellArg routerArgs);
        Restart = "on-failure";
        RestartSec = "5s";
        # Loading a large GGUF takes minutes.
        TimeoutStartSec = "10min";
        ProtectSystem = "strict";
        ProtectHome = protectHome;
        PrivateTmp = true;
        ReadWritePaths = [
          (toString cfg.stateDir)
          (toString cfg.modelsDir)
        ];
      };
    };

    networking.firewall = lib.mkIf cfg.openFirewall (
      if cfg.openFirewallInterface == null then
        { allowedTCPPorts = [ cfg.port ]; }
      else
        { interfaces.${cfg.openFirewallInterface}.allowedTCPPorts = [ cfg.port ]; }
    );
  };
}
