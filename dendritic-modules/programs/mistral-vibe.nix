{ self, ... }:
{
  flake.homeModules.mistral-vibe =
    { pkgs, ... }:
    {
      programs.mistral-vibe = {
        enable = true;
        # settings = {
        # };
      };
    };
}
