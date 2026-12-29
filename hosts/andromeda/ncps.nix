{
  config,
  ...
}:
{
  services.ncps = {
    enable = true;

    prometheus.enable = true;

    analytics.reporting.enable = false;

    cache = {

      hostName = "ncps-${config.networking.hostName}";

      storage.local = "/mnt/longhorn/ncps";
      tempPath = "/mnt/longhorn/ncps/tmp";

      # raised from 50G: the cache hit ~70GiB and the nightly LRU eviction
      # started deleting fleet-private paths (dec 2026); disk has ~580G free
      maxSize = "200G";
      lru = {
        schedule = "0 3 * * *";
        scheduleTimeZone = "Europe/Copenhagen";
      };

      # pre-generated so the public key can be pinned in ncro's config
      secretKeyPath = config.sops.secrets.NCPS_SECRET_KEY.path;

      # nix copy --to http://andromeda:8501/upload
      allowPutVerb = true;

      # CDC disabled: store whole NARs instead of ~64KiB chunks. Lazy chunking
      # + the nightly LRU eviction left the store inconsistent (2259 "nar not
      # found" migration errors/14d, 571k orphaned chunks in one LRU run,
      # evicted fleet-private paths). Existing chunks are converted with
      # `ncps migrate-chunks-to-nar` on andromeda before this takes effect.
      cdc.enabled = false;

      # ncps refuses to start without at least one upstream URL. Behind ncro
      # this pull-through is mostly inert for cold paths (ncro's races are

      upstream = {
        urls = [ "https://cache.nixos.org" ];
        publicKeys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ];
      };
    };
  };
}
