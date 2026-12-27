{
  config,
  pkgs,
  self,
  ...
}:
let
  inherit (self) inventory;

  # The sub-account is chrooted into its own home directory, so
  # repository paths are relative to it. SSH/SFTP runs on port 23 and

  # sub-account via `install-ssh-key`. Public key:
  # ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK6ckaamET/BKcu0Erzq8EqODm2aNW/gUclRZ25ZqHSX aether-restic-storagebox
  storageboxAlias = "hetzner-storagebox";
  repository = "sftp:${storageboxAlias}:restic/aether";

  passwordFile = config.sops.secrets.RESTIC_REPO_PASSWORD.path;
  sshKeyFile = config.sops.secrets.STORAGEBOX_RESTIC_SSH_KEY.path;

  sqlite3 = "${pkgs.sqlite}/bin/sqlite3";

  common = {
    inherit repository passwordFile;
    initialize = true;
    extraBackupArgs = [ "--one-file-system" ];
    pruneOpts = [
      "--keep-daily 7"
      "--keep-weekly 4"
      "--keep-monthly 6"
    ];

    checkOpts = [ "--read-data-subset=2%" ];
  };
in
{
  # restic's sftp backend shells out to ssh(1); the backup services run as

  programs.ssh.hosts.${storageboxAlias} = {
    order = 100;
    hostname = "${inventory.storage.storageBox.subaccounts.restic.fqdn}";
    user = "${inventory.storage.storageBox.subaccounts.restic.username}";
    port = toString inventory.storage.storageBox.sshPort;
    identityFile = sshKeyFile;
    identitiesOnly = true;
    # The Storage Box drops idle SFTP connections; keep them alive through

    serverAliveInterval = 60;
    serverAliveCountMax = 240;
  };

  # Pinned host key (ssh-keyscan -p 23), matches Hetzner's published Storage
  # Box ED25519 fingerprint SHA256:XqONwb1S0zuj5A1CDxpOSuD2hnAArV1A3wKY7Z3sdgM.
  programs.ssh.knownHosts.storagebox = {
    hostNames = [
      "${inventory.storage.storageBox.subaccounts.restic.fqdn}"
      "[${inventory.storage.storageBox.subaccounts.restic.fqdn}]:${toString inventory.storage.storageBox.sshPort}"
    ];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIICf9svRenC/PLKIL9nk6K/pxQgoiFC41wTNvoIncOxs";
  };

  services.restic.backups = {
    vaultwarden = common // {
      paths = [
        "/mnt/ssd/services/vaultwarden/data"
        "/run/restic-staging/vaultwarden"
      ];
      # The live SQLite db (WAL) is excluded in favour of a consistent staged copy.
      exclude = [ "/mnt/ssd/services/vaultwarden/data/db.sqlite3*" ];
      backupPrepareCommand = ''
        mkdir -p /run/restic-staging/vaultwarden
        ${sqlite3} /mnt/ssd/services/vaultwarden/data/db.sqlite3 ".backup '/run/restic-staging/vaultwarden/db.sqlite3'"
      '';
      backupCleanupCommand = "rm -rf /run/restic-staging/vaultwarden";
      extraBackupArgs = common.extraBackupArgs ++ [
        "--tag"
        "vaultwarden"
      ];
      timerConfig = inventory.lib.systemd.slotTimer "restic-vaultwarden";
    };

    pangolin = common // {
      # config.yml, the SQLite db, the gerbil wireguard key and the ACME certs.
      paths = [
        "/containers/pangolin/config"
        "/run/restic-staging/pangolin"
      ];
      exclude = [
        "/containers/pangolin/config/db/db.sqlite*"
        "/containers/pangolin/config/logs"
        "/containers/pangolin/config/traefik/logs"
      ];
      backupPrepareCommand = ''
        mkdir -p /run/restic-staging/pangolin
        ${sqlite3} /containers/pangolin/config/db/db.sqlite ".backup '/run/restic-staging/pangolin/db.sqlite'"
      '';
      backupCleanupCommand = "rm -rf /run/restic-staging/pangolin";
      extraBackupArgs = common.extraBackupArgs ++ [
        "--tag"
        "pangolin"
      ];
      timerConfig = inventory.lib.systemd.slotTimer "restic-pangolin";
    };

    stalwart = common // {
      # RocksDB under db/ is crash-safe (WAL), so a file-level snapshot of the

      # in restic history (docs/plans/stalwart-v1-migration.md, Phase 4).
      paths = [
        "/var/lib/stalwart"
        "/var/lib/stalwart-migrate"
      ];

      exclude = [
        "/var/lib/stalwart/webui"
        "/var/lib/stalwart/cache"
      ];
      extraBackupArgs = common.extraBackupArgs ++ [
        "--tag"
        "stalwart"
      ];
      timerConfig = inventory.lib.systemd.slotTimer "restic-stalwart";
    };

    netbird = common // {
      paths = [
        "/var/lib/netbird"
        "/run/restic-staging/netbird"
      ];
      exclude = [
        "/var/lib/netbird/store.db*"
        "/var/lib/netbird/events.db*"
        "/var/lib/netbird/idp.db*"
      ];
      backupPrepareCommand = ''
        mkdir -p /run/restic-staging/netbird
        for db in store.db events.db idp.db; do
          ${sqlite3} "/var/lib/netbird/$db" ".backup '/run/restic-staging/netbird/$db'"
        done
      '';
      backupCleanupCommand = "rm -rf /run/restic-staging/netbird";
      extraBackupArgs = common.extraBackupArgs ++ [
        "--tag"
        "netbird"
      ];
      timerConfig = inventory.lib.systemd.slotTimer "restic-netbird";
    };
  };
}
