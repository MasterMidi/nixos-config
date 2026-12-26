{ ... }:
{
  flake.nixosModules.sops =
    { inputs, ... }:
    {
      imports = [ inputs.sops-nix.nixosModules.sops ];
      sops = {

        # sops.defaultSopsFile = "/root/.sops/secrets/example.yaml";
        # defaultSopsFile = ./secrets.sops.yaml;
        age = {
          # This will automatically import SSH keys as age keys
          sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
          # This is using an age key that is expected to already be in the filesystem
          keyFile = "/var/lib/sops-nix/key.txt";

          generateKey = true;
        };

        secrets.TAILSCALE_KEY = {
          sopsFile = ./secrets.sops.yaml;
        };
      };
    };
}
