{
  lib,
  pkgs,
  ...
}:
{
  services.llama-cpp-router = {
    enable = true;
    # Qwen4 (qwen4exp) needs llama.cpp >= v1.1.1; the nixpkgs pin has carried
    # 1.1.1 since the 2026-12-06 channel promotion. The version gate is in
    # plans/zenith-qwen4-llama-tuning.md.
    #
    # Minimized for zenith while iterating on quant/KV combinations:
    # - rocmGpuTargets: the stock build compiles the HIP backend for all 16
    #   upstream gfx targets, which dominates build time. Only zenith's
    #   RX 7800 XT (gfx1101) is needed here.
    # - GGML_CUDA_FA_QUANTS (comma-separated): trim the FlashAttention
    #   vector kernels to this profile's K/V pair. Without a matching pair
    #   the FA vector kernel converts K/V to f16 on every attention call
    #   (the ggml_cuda_flash_attn_ext_vec "converting K and V to f16 instead
    #   (slow)" warning). Every extra combination costs compile time, so add
    #   a pair here only when the KV cache types change. Current pairs:
    #   q4_0-q8_0 = the active profile; q8_0-q8_0 = the quality KV pick
    #   (plan step 3) so it can be A/B tested without a rebuild.
    package = pkgs.llama-cpp-rocm;
      # (pkgs.llama-cpp.override {
      #   # same as pkgs.llama-cpp-rocm (rocmSupport = true), plus the target
      #   # restriction — llama-cpp-rocm's own wrapper takes no extra args
      #   rocmSupport = true;
      #   rocmGpuTargets = [ "gfx1101" ];
      # }).overrideAttrs
      #   (prevAttrs: {
      #     cmakeFlags = prevAttrs.cmakeFlags ++ [
      #       (lib.cmakeFeature "GGML_CUDA_FA_QUANTS" "q4_0-q8_0,q8_0-q8_0")
      #     ];
      #   });
    # Zenith's tailscale address; consumed on the tailnet as http://zenith:8080/v1
    host = "100.109.203.141";
    port = 8080;
    openFirewall = true;
    openFirewallInterface = "tailscale0";
    # Run as michael so the model cache in his home works without any
    # cross-user permission gymnastics (the dedicated llama user cannot
    # traverse /home/michael, mode 0700).
    user = "michael";
    group = "users";
    manageUser = false;
    # Root filesystem is nearly full; the two Qwen4 GGUF splits total ~35 GB,
    # so the model cache lives in michael's home on the big /home partition
    # (1.2 TB free).
    modelsDir = "/home/michael/.cache/llama-cpp-router/models";
    models."qwen4" = {
      # Qwen4-35B-A3B (hybrid Gated DeltaNet / sparse attention, MoE 256+1
      # experts, MTP built in). Every unsloth quant is a two-file split:
      # slot 1 = model weights, slot 2 = the 20.5B-value n-gram
      # "Engram" table (11.5 GB, IQ4_NL). llama.cpp finds slot 2 by the
      # -0000N-of-00002.gguf naming convention; needs llama.cpp >= v1.1.1.
      #
      # UD-IQ4_XS (was UD-Q4_K_M): IQ dequant kernels are the fast path on
      # RDNA3/gfx1101, and this quant is smaller (20.5 vs 21.9 GB resident)
      # and scores higher (95.2 vs 95.0% of BF16, unsloth's tests). The old
      # UD-Q4_K_M splits stay in modelsDir for A/B — revert by swapping the
      # two file names back.
      hfRepo = "unsloth/Qwen4-35B-A3B-GGUF";
      hfFiles = [
        "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"
        "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf"
      ];
      # Starting profile = the measured Qwen3.6 settings from the llama-cpp
      # benchmark plan (see plans/zenith-qwen4-llama-tuning.md for the step
      # ladder), with Qwen4 adjustments: MTP no longer needs a separate
      # -MTP repo (built into every quant), and the n-gram table is pinned
      # to system RAM instead of VRAM (only 10 of 40 layers keep a KV
      # cache, so long contexts are cheap for this hybrid architecture).
      contextSize = 262144;
      # 512K context needs ~3.5 GiB more VRAM than the measured 262k profile
      # (router measured 12458 MiB at 262k, ~16 GiB free incl. the desktop),
      # and the MTP drafter adds its own f16 KV cache (~1.3 GiB at 512K)
      # plus ~1 GiB compute buffers that the router's fit estimate does not
      # count — N=32 died at the MTP kv cache, N=34 at the MTP compute
      # buffers. N=36 funds both.
      nCpuMoe = 32;
      cacheTypeK = "q8_0";
      cacheTypeV = "q8_0";
      batchSize = 2048;
      ubatchSize = 256;
      loadMode = "none";
      specType = "draft-mtp";
      specDraftNMax = 2;
      # Thinking mode on (Qwen4 default effort: high). Long thinking runs
      # make decode speed the metric that matters.
      reasoning = "on";
      jinja = true;
      parallel = 1;
      extraSettings = {
        # Keep the 11.5 GB n-gram table in system RAM, not VRAM.
        ot = "per_layer_token_embd=CPU";
        # GPU-side cache for the CPU-resident MoE experts (-ncmoe 36): lets
        # hot experts of the RAM layers be uploaded to VRAM instead of being
        # computed on the CPU on every miss. 0 (default) disables it.
        "moe-cache-mib" = 4096;
        # Qwen4 recommended sampling for thinking mode (reasoning=on).
        temp = 1.0;
        "top-p" = 0.95;
        "top-k" = 20;
        "presence-penalty" = 0;
        "min-p" = 0;
      };
    };
  };

  # The service runs as michael and needs the GPU device groups
  # (video: /dev/dri/card*, render: /dev/dri/renderD* and /dev/kfd,
  # per systemd 262 50-udev-default.rules).
  users.users.michael.extraGroups = [
    "video"
    "render"
  ];

  # TESTING MODE: run the service sandbox-free (models live in michael's
  # home, which defeats ProtectHome/ProtectSystem anyway). Re-enable the
  # module defaults once the model cache moves back to a service-owned
  # directory.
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
