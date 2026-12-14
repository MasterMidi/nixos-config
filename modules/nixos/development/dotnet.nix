{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.development.dotnet;

  riderOptions = {
    options = {
      enable = lib.mkEnableOption "Enables JetBrains Rider IDE";

      addHyprlandCompat = lib.mkEnableOption "Adds Hyprland config rules for better compatibility with JetBrains IDEs (like Rider)";
    };
  };

  dotnetSdkPackage =
    with pkgs.dotnetCorePackages;
    if cfg.sdkVersion != null then
      lib.getAttr cfg.sdkVersion pkgs.dotnetCorePackages
    # Otherwise, you might fall back to a default or require the user to set it.
    else

      sdk_9_0;
in
{
  options.development.dotnet = {
    enable = lib.mkEnableOption "Add development tools for .NET";

    rider = lib.mkOption {
      type = lib.types.submodule riderOptions;
      default = { };
      description = "Options for configuring the JetBrains Rider IDE.";
    };

    sdkVersion = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Specifies the .NET SDK version to install from pkgs.dotnetCorePackages.
        Set to a string like "sdk_6_0", "sdk_7_0", "sdk_8_0", "sdk_9_0", etc.
        If null, a default version (currently 9.0) will be used.
      '';
    };

  };

  config = lib.mkIf cfg.enable {
    # Rider 2026.2.4 is marked insecure upstream; permit it explicitly
    nixpkgs.config.permittedInsecurePackages = lib.mkIf cfg.rider.enable [
      "rider-2026.2.4"
    ];

    environment.systemPackages = with pkgs; [

      dotnetSdkPackage

      (lib.mkIf cfg.rider.enable jetbrains.rider)

    ];

    home-manager.users.michael.wayland.windowManager.hyprland.settings.window_rule =
      lib.mkIf (cfg.rider.enable && cfg.rider.addHyprlandCompat)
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
  };
}
