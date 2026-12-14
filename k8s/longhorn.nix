{
  pkgs,
  config,
  inventory,
  ...
}:
let
  hetznerRecurringJobSelector = [
    {
      name = "hetzner-backup";
      isGroup = true;
    }
  ];
in
{
  kubernetes.resources.longhorn-system = {
    StorageClass.longhorn-database = {
      metadata.annotations."storageclass.kubernetes.io/is-default-class" = "false";
      provisioner = "driver.longhorn.io";
      allowVolumeExpansion = true;
      reclaimPolicy = "Retain";
      volumeBindingMode = "Immediate";
      parameters = {
        numberOfReplicas = "1";
        backupTargetName = "hetzner";
        dataLocality = "best-effort";
        fsType = "xfs";
        staleReplicaTimeout = "2880";
        diskSelector = "ssd,fast";

        recurringJobSelector = builtins.toJSON hetznerRecurringJobSelector;

      };
      mountOptions = [
        "noatime"
        "nodiratime"
      ];
    };

    Secret.hetzner-storagebox-cifs = {
      stringData = {
        CIFS_USERNAME = "${inventory.storage.storageBox.subaccounts.longhorn.username}";
        CIFS_PASSWORD = "{{ secrets.hetzner_storage_box_543132_sub1_password }}";
      };
    };

    BackupTarget.hetzner = {
      spec = {
        backupTargetURL = "cifs://${inventory.storage.storageBox.subaccounts.longhorn.fqdn}/${inventory.storage.storageBox.subaccounts.longhorn.username}";
        credentialSecret =
          config.kubernetes.resources.longhorn-system.Secret.hetzner-storagebox-cifs.metadata.name;
        pollInterval = "5m0s";
      };
    };

    RecurringJob.daily-backup = {
      spec = {
        cron = inventory.lib.cron.slotCron "longhorn-backup";
        task = "backup";
        groups = [ "hetzner-backup" ];
        retain = 7;
        concurrency = 1;
        parameters.full-backup-interval = "7";
      };
    };

    RecurringJob.nightly-filesystem-trim = {
      spec = {
        cron = inventory.lib.cron.slotCron "longhorn-filesystem-trim";
        task = "filesystem-trim";
        groups = [ "hetzner-backup" ];
        concurrency = 1;
      };
    };

    RecurringJob.prune-local-snapshots = {
      spec = {
        cron = inventory.lib.cron.slotCron "longhorn-snapshot-prune";
        task = "snapshot-cleanup";
        groups = [ "hetzner-backup" ];
        concurrency = 1;
      };
    };
  };

  helm.releases.longhorn = {
    namespace = "longhorn-system";
    chart = pkgs.fetchHelm {
      repo = "https://charts.longhorn.io";
      chart = "longhorn";
      version = "1.13.0";
      sha256 = "sha256-CK1wZ5RHhD+dzQ9x3LbcA7mUjE4pU9lfc12XCGbGLLs=";
    };

    values = {
      persistence = {
        defaultClass = false;
        defaultFsType = "xfs";
        defaultClassReplicaCount = 1;
        defaultDataLocality = "best-effort";
        reclaimPolicy = "Retain";
        volumeBindingMode = "Immediate";
        disableRevisionCounter = "true";
        unmapMarkSnapChainRemoved = "enabled";
        backupTargetName = "hetzner";
        recurringJobSelector = {
          enable = true;
          jobList = builtins.toJSON hetznerRecurringJobSelector;
        };
      };

      defaultSettings = {
        defaultReplicaCount = 1;
        replicaSoftAntiAffinity = true;
        allowRecurringJobWhileVolumeDetached = true;
      };
    };
  };
}
