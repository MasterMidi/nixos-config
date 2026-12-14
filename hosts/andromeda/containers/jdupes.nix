{ self, ... }:
let
  inherit (self) inventory;
  timer = inventory.lib.systemd.slotTimer "jdupes-media";
in
{
  imports = [ self.modules.nixos.jdupes ];
  services.jdupes = {
    enable = true;
    jobs.torrent-deduplication = {
      directories = [ "/mnt/hdd/torrents" ];
      recursive = true;
      action = "dedupe";

      hashDatabase = true;
      interval = timer.OnCalendar;

      extraServiceConfig = {
        IOSchedulingClass = "best-effort";
        IOSchedulingPriority = 7;
        CPUSchedulingPolicy = "batch";
        Nice = 10;
      };

      extraTimerConfig = {
        inherit (timer)
          Persistent
          RandomizedDelaySec
          ;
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
      interval = timer.OnCalendar;

      extraServiceConfig = {
        IOSchedulingClass = "best-effort";
        IOSchedulingPriority = 7;
        CPUSchedulingPolicy = "batch";
        Nice = 10;
      };

      extraTimerConfig = {
        inherit (timer)
          Persistent
          RandomizedDelaySec
          ;
      };
    };
  };
}
