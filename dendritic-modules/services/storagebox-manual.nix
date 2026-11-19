{ ... }:
{
  # Lazy sshfs mount of the "manual-backup" Hetzner Storage Box sub-account
  # (u560578-sub3, home directory "manual-backup/", created in
  # infra/hcloud-storage-box.nix) for hand-saved backups like the Wii NAND
  # dump or DVD rips. The module is imported (and therefore active) directly
  # in the default.nix of meridian and zenith.
  #
  # The mount is a systemd automount: nothing connects at boot, the first
  # access to the mount point mounts it over SFTP (port 23), and systemd
  # unmounts it again after the idle timeout. sshfs performs no local
  # permission checks by default, so together with allow_other every local
  # user shares the full read/write access of the sub-account -- intended for
  # these single-user hosts.
  #
  # A host importing this module must define the STORAGEBOX_MANUAL_SSH_KEY
  # SOPS secret (see hosts/<host>/secrets/default.nix) and install the
  # matching public key on the sub-account once:
  #   cat key.pub | ssh -p 23 u560578-sub3@u560578-sub3.your-storagebox.de install-ssh-key
  flake.nixosModules.storagebox-manual =
    {
      lib,
      config,
      ...
    }:
    let
      cfg = config.services.storagebox-manual;
      # ssh(1) Host alias; resolved through the programs.ssh.hosts block
      # below, like the restic storage box alias in hosts/aether/backup.nix.
      alias = "hetzner-storagebox-manual";
    in
    {
      options.services.storagebox-manual = {
        username = lib.mkOption {
          type = lib.types.str;
          default = "u560578-sub3";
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
          port = 23;
          identityFile = cfg.sshKeyFile;
          identitiesOnly = true;
          # Fail fast instead of hanging when the box cannot be reached, and
          # detect dead connections within ~45s (sshfs(1) recommends this
          # combination, together with the reconnect mount option below).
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
            "[${cfg.server}]:23"
          ];
          publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIICf9svRenC/PLKIL9nk6K/pxQgoiFC41wTNvoIncOxs";
        };

        # The automount is performed by root, but keep user_allow_other on so
        # user-level sshfs mounts with allow_other keep working.
        programs.fuse.userAllowOther = true;

        fileSystems."${cfg.mountPoint}" = {
          # On port 23 the Storage Box SFTP server exposes the sub-account's
          # home folder (manual-backup) under "/home"; "/" is an inaccessible
          # pseudo-root whose listing fails with EACCES, which file managers
          # then show as an empty folder.
          device = "${alias}:/home";
          # fsType "sshfs" makes NixOS pull sshfs into system.fsPackages
          # automatically (nixos/modules/tasks/filesystems/sshfs.nix).
          fsType = "sshfs";
          options = [
            # No connection until the mount point is accessed, and unmount
            # again after 10 idle minutes.
            "noauto"
            "x-systemd.automount"
            "x-systemd.idle-timeout=10min"
            # Give up quickly instead of hanging the accessing process when
            # the box or the network is down.
            "x-systemd.mount-timeout=30"
            "_netdev"
            # Share the sub-account's read/write access with every local
            # user; sshfs skips local permission checks as long as
            # default_permissions is not given.
            "allow_other"
            # Transparently re-establish dropped connections (laptop!).
            "reconnect"
            # Show files owned by the connecting user as root:root.
            "idmap=user"
          ];
        };
      };
    };
}
