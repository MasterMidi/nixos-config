{ ... }:
{
  sops.secrets = {
    # Private key for the lazy sshfs mount of the manual-backup Storage Box
    # sub-account (u560578-sub3, see dendritic-modules/services/
    # storagebox-manual.nix). The matching public key must be installed on
    # the sub-account once with:
    #   cat meridian.pub | ssh -p 23 u560578-sub3@u560578-sub3.your-storagebox.de install-ssh-key
    # Public key (generated 2026-11-19):
    #   ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJVkbJcQqIkaL02hKRgw6W9aDW01p38yoyLepBo9iYJr meridian-storagebox-manual
    STORAGEBOX_MANUAL_SSH_KEY = {
      sopsFile = ./secrets.sops.yaml;
      mode = "0600";
    };
  };
}
