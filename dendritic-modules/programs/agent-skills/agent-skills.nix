{ self, ... }:
{
  flake.overlays.default = final: prev: {
    modern-web-guidance = prev.callPackage ./modern-web-guidance { };
  };

  perSystem =
    { pkgs, ... }:
    {
      packages.modern-web-guidance = pkgs.callPackage ./modern-web-guidance { };
    };

  flake.homeModules.agent-skills =
    { pkgs, ... }:
    {
      agents.skills = {
        skills = {
          no-comments.source = ./no-comments;
          commit-message.source = ./commit-message;
        };

        # The package ships the skill (the official npm distribution) under
        # share/skills/.
        packages = [ self.packages.${pkgs.system}.modern-web-guidance ];
      };

      # The modern-web-guidance skill shells out to
      # `npx modern-web-guidance@latest`, so hosts with this module need
      # Node.js (>= 22) on PATH.
      home.packages = [ pkgs.nodejs ];
    };
}
