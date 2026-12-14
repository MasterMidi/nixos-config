{
  windows.nightly = {
    start = "22:00";
    end = "06:00";
    description = "Nightly window where heavy services are allowed to run.";
  };

  defaults = {
    jitter = "30m";
    # Catch up after downtime instead of skipping a cycle.
    persistent = true;
  };

  slots = {
    restic-vaultwarden = {
      time = "02:30";
      host = "aether";
    };
    restic-pangolin = {
      time = "03:30";
      host = "aether";
    };
    restic-stalwart = {
      time = "04:30";
      host = "aether";
    };
    restic-netbird = {
      time = "05:30";
      host = "aether";
    };

    longhorn-backup = {
      time = "23:00";
      host = "k8s";
    };
    longhorn-filesystem-trim = {
      time = "00:30";
      host = "k8s";
    };
    longhorn-snapshot-prune = {
      time = "01:00";
      host = "k8s";
    };

    jdupes-media = {
      time = "00:00";
      frequency = "monthly";
      host = "andromeda";
    };
  };
}
