{ self, ... }:
{
  flake.homeModules.opencode =
    { pkgs, config, ... }:
    let
      # The itsSivvis/opencode-mistral-vibe plugin runs a Python bridge that
      # imports Vibe's runtime. Its auto-discovery (a `python` sibling next to
      # the realpath of `vibe`, or a space-free shebang) does not match the
      # nixpkgs wrapper, so point it at an interpreter that has Vibe's
      # site-packages on PYTHONPATH. OPENCODE_VIBE_PYTHON must be in the
      # server's environment, so bake it into the opencode binary wrapper
      # instead of a session variable.
      vibePython = pkgs.writeShellScriptBin "vibe-python" ''
        export PYTHONPATH="${pkgs.mistral-vibe}/${pkgs.python3.sitePackages}:${
          pkgs.lib.concatStringsSep ":" (
            map (p: "${p}/${pkgs.python3.sitePackages}") pkgs.mistral-vibe.dependencies
          )
        }''${PYTHONPATH:+:$PYTHONPATH}"
        exec ${pkgs.python3}/bin/python3 "$@"
      '';
      opencodePackage =
        if (config.programs.mistral-vibe.enable or false) then
          pkgs.symlinkJoin {
            name = "opencode-with-vibe-env";
            # Home Manager's opencode module wraps
            # cfg.package.meta.mainProgram, which symlinkJoin does not
            # inherit from pkgs.opencode — declare it explicitly.
            meta.mainProgram = "opencode";
            paths = [ pkgs.opencode ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/opencode --set OPENCODE_VIBE_PYTHON "${vibePython}/bin/vibe-python"
            '';
          }
        else
          pkgs.opencode;
    in
    {
      home.packages = [
        # Waiting for #554904 (https://github.com/NixOS/nixpkgs/pull/554904)
        (pkgs.openspec.overrideAttrs (
          finalAttrs: _previousAttrs: {
            version = "1.10.0";

            src = pkgs.fetchFromGitHub {
              owner = "Fission-AI";
              repo = "OpenSpec";
              tag = "v${finalAttrs.version}";
              hash = "sha256-2wD99+Ma1VZKWG7CJeHDbuT3Td40b/4o0TDKEyQNzBQ=";
            };

            pnpmDeps = pkgs.fetchPnpmDeps {
              inherit (finalAttrs) pname version src;
              pnpm = pkgs.pnpm_10;
              fetcherVersion = 3;
              hash = "sha256-n+tFm3GvMV3vH2A+1LTJbqxzgk5wOCJ7kng/0y56Zlk=";
            };
          }
        ))
      ];

      programs.opencode = {
        package = opencodePackage;
        enable = true;
        # Modern Web Guidance runs its searches through npx (Node.js >= 22).
        extraPackages = [ pkgs.nodejs ];
        skills.modern-web-guidance = "${pkgs.fetchurl {
          url = "https://raw.githubusercontent.com/GoogleChrome/modern-web-guidance/9eb7c2884b645e85d6da1731fcaa96f5146f01a6/skills/modern-web-guidance/SKILL.md";
          hash = "sha256-XCLySx14b0nzNWBvf8qo27H61zsVzI+RngUGAXCa0fk=";
        }}";
        settings = {
          plugins = [
            "@slkiser/opencode-quota@6.0.0"
            # Mistral Vibe integration: routes Mistral model requests through
            # Vibe's own runtime and credentials, so usage is metered like the
            # vibe CLI. Requires mistral-vibe 3.1.x (checked at the version
            # boundary upstream). Pin = v0.1.6.
            "github:itsSivvis/opencode-mistral-vibe#75b9b2a15d5c92ddb4b0441a9a316ee035b4e763"
          ];
          model = "mistral/zai-glm-5-3";
          default_agent = "learn";
          providers = {
            # zenith's local llama.cpp router (see services.llama-cpp-router):
            # Qwen4-35B-A3B, OpenAI-compatible API on the tailnet, no auth.
            # headerTimeout is generous because a cold 512k fill can take
            # minutes before the first streamed token arrives.
            zenith = {
              name = "Zenith llama.cpp";
              package = "@opencode/ai/providers/openai-compatible";
              settings = {
                baseURL = "http://zenith:8080/v1";
                headerTimeout = 900000;
              };
              models.qwen4 = {
                name = "Qwen4 35B A3B (thinking)";
                # Fallback catalog values are 200k/32k and assume tool support;
                # declare the real limits and shapes. Output cap covers
                # Qwen's recommended 262k reasoning tokens.
                capabilities = {
                  tools = true;
                  input = [ "text" ];
                  output = [ "text" ];
                };
                limit = {
                  context = 524288;
                  output = 262144;
                };
                # llama.cpp streams thinking in reasoning_content and takes
                # max_tokens (not max_completion_tokens).
                compatibility = {
                  reasoningField = "reasoning_content";
                  maxTokensField = "max_tokens";
                };
              };
            };
          };
          agents = {
            title.model = "mistral/zai-glm-5-3-flash";
            explore.model = "mistral/zai-glm-5-3-flash";
            general.model = "mistral/zai-glm-5-3";
            qwen4.model = "zenith/qwen4";
          };
        };
        # OpenCode 2 ignores tui.json and manages terminal plugins in its own
        # app-owned cli.json, so programs.opencode.tui is not used here.
        agents = ./agents;
      };
      xdg.configFile."opencode/opencode-quota/settings.jsonc".text = builtins.toJSON {
        # opencode-quota 6.x settings (OpenCode 2 plugin API)
        sidebar.show = true;
        collapsed.show = false;
        statusLine.show = true;
        toast.show = false;
        words.percent = "remaining";

        # Track the Mistral connection instead of OpenAI. Mistral has no
        # built-in quota provider; /quota_usage still reports its tokens/cost.
        providers.off = [ "openai" ];
        context = ''
          # Version control

          Use `jj` exclusively for all version-control operations. Never run `git` directly; if a Git subcommand is necessary, invoke it only as `jj git ...`. Prefer native `jj` commands for status, diffs, history, commits, and other VCS work. Apply this rule in every repository and to any delegated agent, even when project instructions show direct `git` commands.
        '';
      };
    };

  flake.homeModules.opencode-copilot =
    { lib, ... }:
    {
      imports = [ self.homeModules.opencode ];

      # Use the work GitHub Copilot subscription for every configured agent.
      programs.opencode.settings = {
        model = lib.mkForce "github-copilot/gpt-6.2-sol";
        agents = {
          title.model = lib.mkForce "github-copilot/claude-haiku-5.5";
          explore.model = lib.mkForce "github-copilot/claude-haiku-5.5";
          general.model = lib.mkForce "github-copilot/claude-sonnet-5.5";
          complex.model = lib.mkForce "github-copilot/gpt-6.2-astra#high";
        };
      };
    };
}
