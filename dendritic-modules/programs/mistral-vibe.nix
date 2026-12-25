{ ... }:
{
  flake.homeModules.mistral-vibe =
    { pkgs, ... }:
    {
      programs.mistral-vibe.enable = true;

      # NixOS MCP server, referenced from the runtime ~/.vibe/config.toml
      # (programs.mistral-vibe.settings stays unmanaged). Stock nixpkgs
      # vibe exports no PYTHONPATH, so mcp-nixos's own Python environment
      # resolves cleanly when vibe spawns it as a stdio MCP server.
      home.packages = [ pkgs.mcp-nixos ];
    };
}
