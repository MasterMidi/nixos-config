{ ... }:
{
  flake.nixosModules.tailscale-autoconnect =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    let
      cfg = config.services.tailscale.autoConnect;
      package = config.services.tailscale.package;
    in
    {
      meta.maintainers = with lib.maintainers; [ mrene ];

      options.services.tailscale.autoConnect = {
        enable = lib.mkEnableOption "Enable the autoconnect to tailscale on devices";

        apiKeyFile = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "The path to a file containing the authentication key";
        };
      };

      config = lib.mkIf (cfg.enable && config.services.tailscale.enable) {

        systemd.services.tailscale-autoconnect = {
          description = "Automatic connection to Tailscale";

          after = [
            "network-pre.target"
            "tailscale.service"
          ];
          wants = [
            "network-pre.target"
            "tailscale.service"
          ];
          wantedBy = [ "multi-user.target" ];

          serviceConfig.Type = "oneshot";

          script = ''
            # wait for tailscaled to settle
            sleep 2

            # check if we are already authenticated to tailscale
            status="$(${pkgs.getExe package} status -json | ${pkgs.getExe pkgs.jq} -r .BackendState)"
            if [ $status = "Running" ]; then # if so, then do nothing
              exit 0
            fi

            # otherwise authenticate with tailscale
            ${pkgs.getExe package} up -authkey $(cat ${cfg.apiKeyFile})
          '';
        };
      };
    };
}
