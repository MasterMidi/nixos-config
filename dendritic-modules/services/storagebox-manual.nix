{ ... }:
{
  # Lazy sshfs mount of the "manual-backup" Hetzner Storage Box sub-account

  # infra/hcloud-storage-box.nix) for hand-saved backups like the Wii NAND

  # The mount is a systemd automount: nothing connects at boot, the first
  # access to the mount point mounts it over SFTP (port 23), and systemd

  # A host importing this module must define the STORAGEBOX_MANUAL_SSH_KEY
  # SOPS secret (see hosts/<host>/secrets/default.nix) and install the

  #   cat key.pub | ssh -p 23 u560578-sub3@u560578-sub3.your-storagebox.de install-ssh-key
  flake.nixosModules.storagebox-manual =
    {
      lib,
      config,
      self,
      ...
    }:
    let
      inherit (self) inventory;
      cfg = config.services.storagebox-manual;
      alias = "hetzner-storagebox-manual";
    in
    {
      options.services.storagebox-manual = {
        username = lib.mkOption {
          type = lib.types.str;
          default = "${inventory.storage.storageBox.subaccounts.manual.username}";
          description = ''
            Username of the manual-backup Storage Box sub-account. Hetzner
            assigns the username at creation time.
            After applying infra/hcloud-storage-box.nix, verify with
            `tofu output storage_box_manual_subaccount_username` and update
            this option everywhere if it differs.
          '';
        };

        server = lib.mkOption {
          type = lib.types.str;
          description = "SFTP hostname of the sub-account.";
        };

        mountPoint = lib.mkOption {
          type = lib.types.path;
          default = "/mnt/storagebox";
          description = "Mount point for the sub-account's home directory.";
        };

        sshKeyFile = lib.mkOption {
          type = lib.types.path;
          description = ''
            OpenSSH private key authorized on the sub-account. Defaults to
            the STORAGEBOX_MANUAL_SSH_KEY SOPS secret, which the importing
            host must define.
          '';
        };
      };

      config = {
        services.storagebox-manual = {
          server = lib.mkDefault "${cfg.username}.your-storagebox.de";
          sshKeyFile = lib.mkDefault config.sops.secrets.STORAGEBOX_MANUAL_SSH_KEY.path;
        };

        assertions = [
          {
            assertion = config.sops.secrets ? STORAGEBOX_MANUAL_SSH_KEY;
            message = "services.storagebox-manual requires the STORAGEBOX_MANUAL_SSH_KEY SOPS secret (see hosts/<host>/secrets/default.nix).";
          }
        ];

        programs.ssh.hosts.${alias} = {
          order = 100;
          hostname = cfg.server;
          user = cfg.username;
          port = toString inventory.storage.storageBox.sshPort;
          identityFile = cfg.sshKeyFile;
          identitiesOnly = true;

          connectTimeout = 15;
          strictHostKeyChecking = true;
          serverAliveInterval = 15;
          serverAliveCountMax = 3;
        };

        # Pinned host key (Hetzner publishes one ED25519 key for all Storage
        # Boxes, fingerprint SHA256:XqONwb1S0zuj5A1CDxpOSuD2hnAArV1A3wKY7Z3sdgM
        # -- verify with `ssh-keyscan -p 23 <server>`).
        programs.ssh.knownHosts.storagebox-manual = {
          hostNames = [
            cfg.server
            "[${cfg.server}]:${toString inventory.storage.storageBox.sshPort}"
          ];
          publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIICf9svRenC/PLKIL9nk6K/pxQgoiFC41wTNvoIncOxs";
        };

        programs.fuse.userAllowOther = true;

        fileSystems."${cfg.mountPoint}" = {
          # On port 23 the Storage Box SFTP server exposes the sub-account's

          device = "${alias}:/home";

          fsType = "sshfs";
          options = [

            "noauto"
            "x-systemd.automount"
            "x-systemd.idle-timeout=10min"

            "x-systemd.mount-timeout=30"
            "_netdev"

            "allow_other"

            "reconnect"

            "idmap=user"
          ];
        };
      };
    };
}
