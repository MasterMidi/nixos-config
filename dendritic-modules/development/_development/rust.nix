# https://github.com/oxalica/rust-overlay
{
  pkgs,
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = config.development.rust;

  rustRoverOptions = {
    options = {
      enable = lib.mkEnableOption "Enables JetBrains RustRover IDE";

      addHyprlandCompat = lib.mkEnableOption "Adds Hyprland config rules for better compatibility with JetBrains IDEs (like RustRover)";
    };
  };

  rustPackage =
    if cfg.version != null then
      pkgs.rust-bin.${cfg.version}.${cfg.profile}

    else
      pkgs.rust-bin.${cfg.channel}.latest.${cfg.profile};
in
{
  options.development.rust = {
    enable = lib.mkEnableOption "Add development tools for rust";

    rustRover = lib.mkOption {
      type = lib.types.submodule rustRoverOptions;
      default = { };
      description = "Options for configuring the JetBrains RustRover IDE.";
    };

    version = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "When set (e.g., '1.70.0'), will ignore 'channel' and use this specific version of the Rust toolchain from rust-overlay.";
    };

    channel = lib.mkOption {
      type = lib.types.enum [
        "stable"
        "beta"
        "nightly"
      ];
      default = "stable";
      description = "Specifies the Rust release channel to use if 'version' is not set.";
    };

    profile = lib.mkOption {
      type = lib.types.enum [
        "default"
        "minimal"
      ];
      default = "default";
      description = "Specifies the installation profile for the Rust toolchain.";
    };
  };

  config = lib.mkIf cfg.enable {
    nixpkgs.overlays = [ inputs.rust-overlay.overlays.default ];

    environment.systemPackages = with pkgs; [

      rustPackage

      (lib.mkIf cfg.rustRover.enable jetbrains.rust-rover)

    ];

    home-manager.users.michael.wayland.windowManager.hyprland.settings.window_rule =
      lib.mkIf (cfg.rustRover.enable && cfg.rustRover.addHyprlandCompat)
        [

          {
            match.class = "^jetbrains-.*$";
            match.title = "^win[0-9]+$";
            float = true;
          }
          {
            match.class = "^jetbrains-.*$";
            match.title = "^win[0-9]+$";
            no_focus = true;
          }
        ];

    # https://intellij-support.jetbrains.com/hc/en-us/articles/206544519-Directories-used-by-the-IDE-to-store-settings-caches-plugins-and-logs
    # This often requires setting environment variables or creating config files

    # https://github.com/theCapypara/nix-jetbrains-plugins

  };
}
