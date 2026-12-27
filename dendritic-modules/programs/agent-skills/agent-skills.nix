{ self, ... }:
{
  flake.overlays.default = final: prev: {
    modern-web-guidance = prev.callPackage ./_packages/modern-web-guidance { };
    playwright-cli = prev.callPackage ./_packages/playwright-cli { };
    longhorn-cli = prev.callPackage ./_packages/longhorn-cli { };
    icm-architect = prev.callPackage ./_packages/icm-architect { };
    egm = prev.callPackage ./_packages/egm { };
  };

  perSystem =
    { pkgs, ... }:
    {
      packages.modern-web-guidance = pkgs.callPackage ./_packages/modern-web-guidance { };
      packages.playwright-cli = pkgs.callPackage ./_packages/playwright-cli { };
      packages.longhorn-cli = pkgs.callPackage ./_packages/longhorn-cli { };
      packages.icm-architect = pkgs.callPackage ./_packages/icm-architect { };
      packages.egm = pkgs.callPackage ./_packages/egm { };
    };

  flake.homeModules.agent-skills =
    { pkgs, ... }:
    {
      agents.skills = {
        skills = {
          agent-memory.source = ./agent-memory;
          no-comments.source = ./no-comments;
          commit-message.source = ./commit-message;
          security-audit.source = ./security-audit;
          security-patch.source = ./security-patch;
        };

        packages = [
          self.packages.${pkgs.system}.modern-web-guidance
          self.packages.${pkgs.system}.playwright-cli
          self.packages.${pkgs.system}.longhorn-cli
          self.packages.${pkgs.system}.icm-architect
        ];

        # egm ships its skills beside the agents/, resources/, and docs/
        # they resolve via ../../ at run time, so the bundle's skills/
        # directory is installed as-is rather than reshaped into
        # share/skills.
        bundles = [
          "${self.packages.${pkgs.system}.egm}/skills"
        ];
      };

      home.packages = [
        # modern-web-guidance shells out to `npx modern-web-guidance@latest`,
        # so its hosts need Node.js (>= 22) on PATH.
        pkgs.nodejs
        self.packages.${pkgs.system}.playwright-cli
        # longhorn-cli is packaged in this flake; the skill shells out to
        # longhornctl, which needs a cluster-admin kubeconfig (provided by
        # homeModules.k8s-cluster-administration).
        self.packages.${pkgs.system}.longhorn-cli
      ];
    };
}
