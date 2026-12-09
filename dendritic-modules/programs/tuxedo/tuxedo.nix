{ ... }:
{
  flake.homeModules.tuxedo =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.tuxedo;
      settingsFormat = pkgs.formats.toml { };
    in
    {
      options.programs.tuxedo = {
        enable = lib.mkEnableOption "tuxedo, a keyboard-driven terminal UI for todo.txt";

        package = lib.mkPackageOption pkgs "tuxedo" { };

        settings = lib.mkOption {
          type = settingsFormat.type;
          default = { };
          description = ''
            Configuration written to {file}`$XDG_CONFIG_HOME/tuxedo/config.toml`.
            This file is read-only, so changes made in Tuxedo cannot be saved.
          '';
        };
      };

      config = lib.mkMerge [
        {
          programs.tuxedo = {
            enable = lib.mkDefault true;
            settings = {
              group_by = lib.mkDefault "due";
              sort = lib.mkDefault "priority";
              link = {
                gh-rit = lib.mkDefault "https://github.com/Danske-Regioner-Miljoe-Tvaerregional/raastofit/issues/{}";
                gh-rit-old = lib.mkDefault "https://github.com/Danske-Regioner-Miljoe-Tvaerregional/RIT/issues/{}";
                gh-rhs = lib.mkDefault "https://github.com/Danske-Regioner-Miljoe-Tvaerregional/Hoering/issues/{}";
                gh-tdb = lib.mkDefault "https://github.com/Danske-Regioner-Miljoe-Tvaerregional/TemaUpdater/issues/{}";
              };
            };
          };
        }

        (lib.mkIf cfg.enable {
          home.packages = [ cfg.package ];

          xdg.configFile."tuxedo/config.toml".source = settingsFormat.generate "tuxedo-config" cfg.settings;
        })
      ];
    };
}
