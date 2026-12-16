{
  config,
  inputs,
  self,
  ...
}:
{
  flake = {
    nixosConfigurations.voyager = inputs.nixos-raspberrypi.lib.nixosSystem {
      specialArgs = {
        inherit inputs self;
        inherit (inputs) nixos-raspberrypi;
      };
      modules = [
        ./configuration.nix
        ./system.nix

        self.nixosModules.openthread-border-router
        inputs.nixos-raspberrypi.nixosModules.sd-image

        {

          imports = with inputs.nixos-raspberrypi.nixosModules; [
            raspberry-pi-3.base
          ];

          sdImage.compressImage = true;

          nixpkgs.overlays = [ self.overlays.default ];
        }

        {
          networking.firewall.allowedTCPPorts = [
            8081
            8080
            8082
          ];

          services.openthread-border-router = {
            enable = true;
            backboneInterface = "enu1u1";
            rest = {
              listenAddress = "::";
            };
            web = {
              enable = true;
              listenAddress = "::";
            };
            radio = {
              device = "/dev/serial/by-id/usb-dresden_elektronik_ConBee_III_DE03188707-if00-port0";
              baudRate = 115200;
              flowControl = false;
            };
          };

          boot.kernelModules = [
            "br_netfilter"
            "iptable_nat"
            "iptable_filter"
            "iptable_mangle"
            "xt_NAT"
            "ipt_MASQUERADE"
            "ip6_tables"
            "ip6table_filter"
            "ip6table_nat"
            "ip6table_mangle"
            "tun"
          ];

          networking.firewall.checkReversePath = "loose";

          networking.nat.enable = true;
          networking.nat.externalInterface = "enu1u1";

          # 3. Enable legacy iptables compatibility (OTBR relies on this)
          networking.nftables.enable = false; # Ensure we aren't "nftables only"
          networking.firewall.enable = true;

          # boot.kernelPackages = lib.mkForce pkgs.linuxPackages;

          # This forces NixOS to include all legacy iptables/NAT modules in the build.
          virtualisation.docker.enable = true;
        }

        self.nixosModules.common
        self.nixosModules.nix
        self.nixosModules.sops

        self.nixosModules.users-root
        self.nixosModules.users-michael-server
      ];
    };
  };

  deploy.nodes.voyager = {
    hostname = "voyager";
    profiles.system = {
      sshUser = "root";
      path = config.deploy.lib.aarch64-linux.activate.nixos self.nixosConfigurations.voyager;
      remoteBuild = false;
      magicRollback = true;
      autoRollback = true;
    };
  };
}
