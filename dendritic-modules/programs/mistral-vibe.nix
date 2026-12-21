{ ... }:
{
  flake.homeModules.mistral-vibe =
    { pkgs, ... }:
    let
      vibe = pkgs.mistral-vibe;

      # nixpkgs wraps Python programs with an in-script site.addsitedir
      # prelude and deliberately does not export PYTHONPATH (wrap.sh only
      # prefixes PATH). mistral-vibe re-executes sys.executable for helper
      # processes (background worker, PTY helper, terminal auth); those
      # children run the bare interpreter from the shebang, which can import
      # neither vibe nor cryptography — so MCP stdio servers, including
      # opencode-vibe-agent's host-tool bridge, fail to start. Re-export the
      # site-packages list the wrapper bootstraps as PYTHONPATH so children
      # inherit it. Once nixpkgs exports PYTHONPATH itself the .wrapped
      # prelude disappears and this wrapper becomes a plain exec.
      wrapVibe =
        prog:
        pkgs.writeShellApplication {
          name = prog;
          runtimeInputs = [
            pkgs.gnugrep
            pkgs.coreutils
          ];
          text = ''
            wrapped=${vibe}/bin/.${prog}-wrapped
            if [ -f "$wrapped" ]; then
              pp=$(grep -o "'[^']*/site-packages'" "$wrapped" | tr -d "'" | paste -sd:)
              export PYTHONPATH="$pp''${PYTHONPATH:+:$PYTHONPATH}"
            fi
            exec ${vibe}/bin/${prog} "$@"
          '';
        };
    in
    {
      programs.mistral-vibe = {
        enable = true;
        package = pkgs.symlinkJoin {
          name = "mistral-vibe-wrapped";
          paths = map wrapVibe [
            "vibe"
            "vibe-acp"
            "vibe-app-server"
          ];
        };
      };
    };
}
