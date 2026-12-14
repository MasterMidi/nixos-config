{ self, ... }:
{
  flake.nixosModules.gaze =
    { inputs, config, ... }:
    {
      imports = [ inputs.gaze.nixosModules.default ];

      services.gaze = {
        enable = true;
        gui.enable = true;
        gnome.enable = true;
        gnome.gdmFaceLogin = config.services.displayManager.gdm.enable;

        mutableConfig = false;
        settings = {
          auth = {

            start_delay_ms = 5000;

            require_confirmation_lock_screen = true;
          };
          inference = {
            execution_provider = "cpu";
            device = "cpu";
          };
          security.level = "medium";
          cameras = {
            rgb = "primary";
            ir = "pipewiresrc target-object=v4l2_input.pci-0000_03_00.3-usb-0_3_1.2";
            emitter_enabled = true;
            parallel_capture = "auto";
          };
          liveness = {
            enabled = true;
            max_seconds = 2.0;
            threshold = 0.8;
          };
          storage = {
            encrypt_templates = true;
            unlock_gnome_keyring = config.services.gnome.gnome-keyring.enable;
          };
        };
      };

      security.pam.services.hyprlock.gaze.enable = true;

      security.tpm2.enable = true;

      users.users.michael.extraGroups = [ "tss" ];
    };

  flake.nixosModules.gaze-zenith =
    { inputs, config, ... }:
    {
      imports = [ inputs.gaze.nixosModules.default ];

      services.gaze = {
        enable = true;
        gui.enable = true;
        gnome.enable = true;
        gnome.gdmFaceLogin = config.services.displayManager.gdm.enable;

        mutableConfig = true;
        settings = {
          auth = {

            start_delay_ms = 5000;

            require_confirmation_lock_screen = true;
          };
          inference = {
            execution_provider = "cpu";
            device = "cpu";
          };
          security.level = "medium";
          cameras = {
            rgb = "primary";
            ir = "pipewiresrc target-object=v4l2_input.pci-0000_0c_00.0-usb-0_10_1.2";
            emitter_enabled = true;
            parallel_capture = "auto";
          };
          liveness = {
            enabled = true;
            max_seconds = 2.0;
            threshold = 0.8;
          };
          storage = {
            encrypt_templates = true;
            unlock_gnome_keyring = config.services.gnome.gnome-keyring.enable;
          };
        };
      };

      security.pam.services.hyprlock.gaze.enable = true;

      security.tpm2.enable = true;

      users.users.michael.extraGroups = [ "tss" ];
    };
}
