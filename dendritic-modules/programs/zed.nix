{ ... }:
{
  flake.nixosModules.zed =
    { pkgs, ... }:
    {
      programs.nix-ld = {
        enable = true;
        libraries = with pkgs; [
          stdenv.cc.cc
          zlib
          openssl
        ];
      };

      environment.systemPackages = with pkgs; [
        nixd # Zed's Nix extension looks for it on the local or remote host's PATH.
        nodejs
      ];

      system.activationScripts.zed-wsl-compat = ''
        mkdir -p /usr/bin
        ln -sf ${pkgs.coreutils}/bin/uname /usr/bin/uname
        ln -sf ${pkgs.coreutils}/bin/mkdir /usr/bin/mkdir
        ln -sf ${pkgs.coreutils}/bin/cp /usr/bin/cp
      '';
    };

  flake.homeModules.zed =
    { pkgs, lib, ... }:
    {
      programs.zed-editor = {
        enable = true;
        mutableUserKeymaps = true;
        mutableUserSettings = true;
        mutableUserTasks = true;
        installRemoteServer = true;

        userSettings = {
          code_lens = true;
          lsp.nixd = {
            nixpkgs.expr = "import (builtins.getFlake (builtins.toString ./.)).inputs.nixpkgs { }";
            formatting.command = lib.getExe pkgs.nixfmt;
          };
          languages.Nix.language_servers = [
            "nixd"
          ];
          lsp.vscode-json-languageserver = {
            binary = {
              path = lib.getExe pkgs.vscode-json-languageserver;
              arguments = [ "--stdio" ];
            };
          };
          format_on_save = "on";
          soft_wrap = "editor_width";
        };

        extensions = [
          "nix"
          "toml"
        ];
      };
    };
}
