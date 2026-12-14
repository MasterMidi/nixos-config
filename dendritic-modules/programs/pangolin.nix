{ ... }:
{
  flake.nixosModules.pangolin-client =
    { pkgs, ... }:
    {
      # Pangolin client (https://github.com/fosrl/cli) for reaching private

      environment.systemPackages = [ pkgs.pangolin-cli ];

      # this, enabling Tailscale breaks the Pangolin client's DNS proxy and

      services.tailscale.extraSetFlags = [ "--netfilter-mode=off" ];
    };
}
