{ ... }:
{
  flake.nixosModules.pangolin-client =
    { pkgs, ... }:
    {
      # Pangolin client (https://github.com/fosrl/cli) for reaching private
      # resources behind tunnel.mgrlab.dk.

      # Installed system-wide so `sudo pangolin up` can create the tunnel
      # interface; login state lives in the invoking user's home directory.
      environment.systemPackages = [ pkgs.pangolin-cli ];

      # The Pangolin client also uses CGNAT-range subnets (100.64.0.0/10) for
      # its tunnel. Tailscale's netfilter rules include an anti-spoof DROP in
      # ts-input for all CGNAT-source packets on !tailscale0, which silently
      # kills the Pangolin client's tunnel traffic (its TUN delivers replies
      # via INPUT with CGNAT sources) whenever Tailscale is up. Disable
      # Tailscale's netfilter management: the NixOS firewall already covers
      # what those rules did (tailscale0 is a trusted interface, UDP 41641 is
      # open, and default-deny preserves the anti-spoof protection). Without
      # this, enabling Tailscale breaks the Pangolin client's DNS proxy and
      # all private-resource access. Harmless on hosts without Tailscale.
      services.tailscale.extraSetFlags = [ "--netfilter-mode=off" ];
    };
}
