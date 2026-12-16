{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.development.android;

  flutterOptions = {
    options = {
      enable = lib.mkEnableOption "Enables Flutter SDK and related tools (Dart)";

    };
  };
in
{
  options.development.android = {
    enable = lib.mkEnableOption "Add development tools for Android";

    flutter = lib.mkOption {
      type = lib.types.submodule flutterOptions;
      default = { };
      description = "Options for configuring the Flutter development environment.";
    };

    # e.g., specific Android SDK versions, platform tools, build tools, etc.
  };

  config = lib.mkIf cfg.enable {
    # Add user 'michael' to necessary groups for hardware access (KVM, ADB, UDEV)

    users.users.michael.extraGroups = [
      "kvm"
      "adbusers"
      "udev"
    ];

    environment.systemPackages = with pkgs; [

      android-studio

      (lib.mkIf cfg.flutter.enable flutter)
      (lib.mkIf cfg.flutter.enable dart)

      # android-sdk.platform-tools # Specific platform tools

    ];

    # Automatically accept the Android SDK license

    nixpkgs.config = {
      android_sdk.accept_license = true;
    };

    #   (like system images for emulators, specific API levels) via `android-sdk`

  };
}
