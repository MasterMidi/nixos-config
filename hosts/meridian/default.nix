{ inputs, self, ... }:
{
  flake = {
    nixosConfigurations.meridian = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {
        inherit inputs self;
      };
      modules = [
        inputs.nixos-hardware.nixosModules.lenovo-yoga-7-14ARH7-amdgpu

        self.nixosModules.hyprland
        self.nixosModules.hyprlock
        self.nixosModules.tailscale
        self.nixosModules.netbird-client
        self.nixosModules.pangolin-client
        self.nixosModules.remote-builders

        self.nixosModules.laptop-power-management
        self.nixosModules.power-profile-autoswitch
        self.nixosModules.lenovo-yoga-7-14ARH7-power-management
        self.nixosModules.zed
        self.nixosModules.thunderbird
        self.nixosModules.gaze
        self.nixosModules.storagebox-manual

        ./configuration.nix
        ./development.nix
        ./disko.nix
        self.nixosModules.facter
        ./hardware.nix
        ./secrets
        ./system.nix
        ./user-interface.nix

        self.nixosModules.common
        self.nixosModules.k8s-cluster-administration
        self.nixosModules.fw-updates
        self.nixosModules.avahi
        self.nixosModules.nix-interactive-machine
        self.nixosModules.sops
        self.nixosModules.bluetooth
        self.nixosModules.sound
        self.nixosModules.sound-wh-1000xm3
        self.nixosModules.boot-splash-screen

        self.nixosModules.users-root
        self.nixosModules.users-michael-meridian
        {
          home-manager.users.michael.imports = [
            self.homeModules.git
            self.homeModules.k8s-cluster-administration
            self.homeModules.hyprland
            self.homeModules.hyprlock-meridian
            self.homeModules.jujutsu
            self.homeModules.opencode
            self.homeModules.thunderbird
            self.homeModules.tuxedo
            self.homeModules.zed
            self.homeModules.devenv
            self.homeModules.wluma
            self.homeModules.mistral-vibe
            self.homeModules.agent-skills
          ];
        }
      ];
    };
  };
}
