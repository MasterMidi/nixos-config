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

      maxSize = "50G";
      lru = {
        schedule = "0 3 * * *";
        scheduleTimeZone = "Europe/Copenhagen";
      };

      # pre-generated so the public key can be pinned in ncro's config
      secretKeyPath = config.sops.secrets.NCPS_SECRET_KEY.path;

      # nix copy --to http://andromeda:8501/upload
      allowPutVerb = true;

      cdc = {

        enabled = true;

        lazyChunking = true;
      };

      # ncps refuses to start without at least one upstream URL. Behind ncro
      # this pull-through is mostly inert for cold paths (ncro's races are

      upstream = {
        urls = [ "https://cache.nixos.org" ];
        publicKeys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ];
      };
    };
  };
}
