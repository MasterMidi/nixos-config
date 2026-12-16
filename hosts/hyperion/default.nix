{ inputs, self, ... }:
{
  flake = {
    nixosConfigurations.hyperion = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {
        inherit inputs self;
      };
      modules = [
        inputs.nixos-wsl.nixosModules.default
        self.nixosModules.tailscale
        self.nixosModules.netbird-client
        self.nixosModules.zed
        ./configuration.nix

        self.nixosModules.common

        self.nixosModules.k8s-cluster-administration
        self.nixosModules.nix-interactive-machine
        self.nixosModules.sops

        self.nixosModules.users-root
        self.nixosModules.users-michael-common
        {
          home-manager.users.michael.imports = [
            self.homeModules.git-hyperion
            self.homeModules.k8s-cluster-administration
            self.homeModules.opencode-copilot
            self.homeModules.agent-skills
            self.homeModules.jujutsu-hyperion
            self.homeModules.devenv
            self.homeModules.tuxedo
            self.homeModules.zed
            self.homeModules.mistral-vibe
            self.homeModules.agent-skills
          ];
        }
      ];
    };
  };
}
