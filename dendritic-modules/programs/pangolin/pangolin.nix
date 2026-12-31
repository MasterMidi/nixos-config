{ ... }:
{
  flake.nixosModules.pangolin-client =
    {
      pkgs,
      config,
      self,
      ...
    }:
    let
      inherit (self) inventory;
      endpoint = "https://${inventory.domains.services.tunnel.fqdn}";
    in
    {
      environment.systemPackages = [ pkgs.pangolin-cli ];

      # Tailscale's default netfilter mode breaks the Pangolin client's DNS
      # proxy.
      services.tailscale.extraSetFlags = [ "--netfilter-mode=off" ];

      sops.secrets.PANGOLIN_CLIENT_ENV = {
        sopsFile = ./pangolin-client.sops.yaml;
        mode = "0600";
      };

      # Mirrors the unit `pangolin service install client` generates (fosrl/cli
      # internal/svcmgr/svcmgr_linux.go), but declared here so the binary path
      # tracks pkgs.pangolin-cli across package updates. Credentials come from
      # the environment file, never the command line (upstream: "Args must not
      # contain credentials - use EnvVars for those"). The unit name matches
      # upstream's ClientServiceName so `pangolin service status/logs client`
      # works; do not use `pangolin service uninstall client` — it would remove
      # the NixOS-managed unit symlink.
      systemd.services.pangolin-client = {
        description = "Pangolin machine client (pangolin up client)";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        serviceConfig = {
          Type = "simple";
          User = "root";
          Group = "root";
          EnvironmentFile = config.sops.secrets.PANGOLIN_CLIENT_ENV.path;
          ExecStart = "${pkgs.pangolin-cli}/bin/pangolin up client --attach --endpoint ${endpoint}";
          Restart = "always";
          RestartSec = "2";
          UMask = "0077";
          PrivateTmp = true;
        };
      };
    };
}
