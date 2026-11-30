{
  config,
  ...
}:
{
  # ncps (Nix Cache Proxy Server) — the fleet's binary cache on andromeda. A
  # *pure push store*: no pull-through upstreams (ncro on each machine owns
  # the public caches), it only holds what machines push to it — every
  # locally-built path via the post-build-hook in dendritic-modules/nix.nix,
  # manual `nix copy --to http://andromeda:8501/upload`, and later CI
  # closures. Missing narinfos 404 instantly, so ncro's races stay fast.
  # Signing key: ncps-andromeda (SOPS: NCPS_SECRET_KEY), its public key is
  # trusted fleet-wide via ncro's upstream config.
  services.ncps = {
    enable = true;

    prometheus.enable = true; # /metrics

    cache = {
      # only used when auto-generating a key; we provide our own below
      hostName = "andromeda";

      # shares the NVMe filesystem with Longhorn (588G free of 954G); the
      # tmpfiles rule below creates these dirs with ncps:ncps 0700
      storage.local = "/mnt/longhorn/ncps";
      tempPath = "/mnt/longhorn/ncps/tmp";

      # keep the cache bounded; raise if LRU evicts too eagerly
      maxSize = "20G";
      lru = {
        schedule = "0 3 * * *"; # daily at 03:00
        scheduleTimeZone = "Europe/Copenhagen";
      };

      # pre-generated so the public key can be pinned in ncro's config
      secretKeyPath = config.sops.secrets.NCPS_SECRET_KEY.path;

      # nix copy --to http://andromeda:8501/upload
      allowPutVerb = true;

      cdc = {
        # dedup via content-defined chunking: the host closures overlap a lot
        enabled = true;
        # serve NARs immediately, chunk them in the background
        lazyChunking = true;
      };
    };
  };

  # reachable on the LAN and via tailscale (trusted interface)
  networking.firewall.allowedTCPPorts = [ 8501 ];
}
