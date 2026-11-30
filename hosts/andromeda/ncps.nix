{
  config,
  ...
}:
{
  services.ncps = {
    enable = true;

    prometheus.enable = true; # /metrics

    analytics.reporting.enable = false;

    cache = {
      # labels the cache in telemetry; the signing key comes from the
      # secretKeyPath below, so this is not used to generate a key
      hostName = "ncps-${config.networking.hostName}";

      storage.local = "/mnt/longhorn/ncps";
      tempPath = "/mnt/longhorn/ncps/tmp";

      # keep the cache bounded; raise if LRU evicts too eagerly
      maxSize = "50G";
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

      # ncps refuses to start without at least one upstream URL. Behind ncro
      # this pull-through is mostly inert for cold paths (ncro's races are
      # answered faster by the public caches) while making hot public paths
      # LAN-servable
      upstream = {
        urls = [ "https://cache.nixos.org" ];
        publicKeys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ];
      };
    };
  };
}
