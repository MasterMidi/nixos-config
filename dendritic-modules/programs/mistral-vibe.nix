{ self, ... }:
{
  flake.homeModules.mistral-vibe =
    { pkgs, ... }:
    {
      programs.mistral-vibe = {
        enable = true;

        # Fully manages ~/.vibe/config.toml. Keep in sync with anything set
        # interactively (/model, /config): rebuilds overwrite those.
        settings = {
          theme = "gruvbox";
          active_model = "zai-glm-5-3";

          mcp_servers = [
            {
              name = "nixos";
              transport = "stdio";
              command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
            }
          ];
        };
      };
    };
}
