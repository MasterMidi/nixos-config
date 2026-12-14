{
  lib,
  pkgs,
  ...
}:
{
  services.llama-cpp-router = {
    enable = true;
    # Qwen4 (qwen4exp) needs llama.cpp >= v1.1.1; the nixpkgs pin has carried

    #   upstream gfx targets, which dominates build time. Only zenith's

    #   vector kernels to this profile's K/V pair. Without a matching pair
    #   the FA vector kernel converts K/V to f16 on every attention call

    package = pkgs.llama-cpp-rocm;

    # Zenith's tailscale address; consumed on the tailnet as http://zenith:8080/v1
    host = "100.109.203.141";
    port = 8080;
    openFirewall = true;
    openFirewallInterface = "tailscale0";

    user = "michael";
    group = "users";
    manageUser = false;

    modelsDir = "/home/michael/.cache/llama-cpp-router/models";
    models."qwen4" = {

      # UD-IQ4_XS (was UD-Q4_K_M): IQ dequant kernels are the fast path on

      # UD-Q4_K_M splits stay in modelsDir for A/B — revert by swapping the

      hfRepo = "unsloth/Qwen4-35B-A3B-GGUF";
      hfFiles = [
        "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"
        "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf"
      ];

      # -MTP repo (built into every quant), and the n-gram table is pinned

      contextSize = 262144;

      nCpuMoe = 32;
      cacheTypeK = "q8_0";
      cacheTypeV = "q8_0";
      batchSize = 2048;
      ubatchSize = 256;
      loadMode = "none";
      specType = "draft-mtp";
      specDraftNMax = 2;

      reasoning = "on";
      jinja = true;
      parallel = 1;
      extraSettings = {

        ot = "per_layer_token_embd=CPU";

        "moe-cache-mib" = 4096;

        temp = 1.0;
        "top-p" = 0.95;
        "top-k" = 20;
        "presence-penalty" = 0;
        "min-p" = 0;
      };
    };
  };

  # per systemd 262 50-udev-default.rules).
  users.users.michael.extraGroups = [
    "video"
    "render"
  ];

  systemd.services.llama-cpp-router.serviceConfig = {
    ProtectSystem = lib.mkForce false;
    ProtectHome = lib.mkForce false;
    ReadWritePaths = lib.mkForce [ ];
  };
  systemd.services.llama-cpp-router-download.serviceConfig = {
    ProtectSystem = lib.mkForce false;
    ProtectHome = lib.mkForce false;
    ReadWritePaths = lib.mkForce [ ];
  };

  environment.systemPackages = [
    pkgs.rocmPackages.rocm-smi
    pkgs.radeontop
  ];
}
