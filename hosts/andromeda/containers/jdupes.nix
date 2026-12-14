{ self, ... }:
{
  imports = [ self.modules.nixos.jdupes ];
  services.jdupes = {
    enable = true;
    jobs.torrent-deduplication = {
      directories = [ "/mnt/hdd/torrents" ];
      recursive = true;
      action = "dedupe";

      hashDatabase = true;
      interval = "*-*-01 00:00:00";

      extraServiceConfig = {
        IOSchedulingClass = "best-effort";
        IOSchedulingPriority = 7;
        CPUSchedulingPolicy = "batch";
        Nice = 10;
      };

      extraTimerConfig = {
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };
    jobs.media-deduplication = {
      directories = [
        "/mnt/hdd/torrents"
        "/mnt/hdd/media"
      ];

      paramOrder = true;

      isolate = true;
      recursive = true;
      action = "hardlink";
      hashDatabase = true;
      interval = "*-*-01 00:00:00";

      extraServiceConfig = {
        IOSchedulingClass = "best-effort";
        IOSchedulingPriority = 7;
        CPUSchedulingPolicy = "batch";
        Nice = 10;
      };

      extraTimerConfig = {
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };
  };
}
