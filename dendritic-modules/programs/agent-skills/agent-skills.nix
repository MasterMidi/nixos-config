{ self, ... }:
{
  flake.overlays.default = final: prev: {
    modern-web-guidance = prev.callPackage ./modern-web-guidance { };
    playwright-cli = prev.callPackage ./playwright-cli { };
  };

  perSystem =
    { pkgs, ... }:
    {
      packages.modern-web-guidance = pkgs.callPackage ./modern-web-guidance { };
      packages.playwright-cli = pkgs.callPackage ./playwright-cli { };
    };

  flake.homeModules.agent-skills =
    { pkgs, ... }:
    {
      agents.skills = {
        skills = {
          no-comments.source = ./no-comments;
          commit-message.source = ./commit-message;
        };

        # Both packages ship their skill under share/skills/: playwright-cli
        # the copy bundled in its playwright-core, modern-web-guidance the
        # official npm distribution of the skill.
        packages = [
          self.packages.${pkgs.system}.modern-web-guidance
          self.packages.${pkgs.system}.playwright-cli
        ];
      };

      home.packages = [
        # modern-web-guidance shells out to `npx modern-web-guidance@latest`,
        # so its hosts need Node.js (>= 22) on PATH.
        pkgs.nodejs
        # playwright-cli is packaged in this flake with nixpkgs-provided
        # browsers wired in; the skill shells out to the binary.
        self.packages.${pkgs.system}.playwright-cli
      ];
    };
}
