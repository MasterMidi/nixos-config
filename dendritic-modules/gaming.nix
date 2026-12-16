# Gaming stack: steam, gamemode, supergfxd. Note: sets virtualisation.kvmfr
# options defined in the vfio aspect - import both together on passthrough hosts.
{ ... }:
{
  flake.nixosModules.gaming =
    {
      inputs,
      pkgs,
      lib,
      ...
    }:
    {
      imports = [
        inputs.nix-gaming.nixosModules.platformOptimizations
      ];

      environment.systemPackages = with pkgs; [
        mangohud
        protonup-qt
        protontricks
        winetricks
        wineWow64Packages.waylandFull
        (lutris.override {
          extraPkgs = pkgs: [
            libnghttp2
            winetricks
          ];
        })
      ];

      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        localNetworkGameTransfers.openFirewall = true;
        gamescopeSession.enable = true;
        platformOptimizations.enable = true;

        extraCompatPackages = with pkgs; [

        ];
      };

      hardware.graphics = {
        enable = lib.mkForce true;
        enable32Bit = true;
        extraPackages = with pkgs; [

        ];
        extraPackages32 = with pkgs; [

        ];
      };

      programs.gamemode = {
        enable = true;
        enableRenice = true;
        settings = {
          general = {
            renice = 10;
          };
          gpu = {
            apply_gpu_optimisations = "accept-responsibility";
            gpu_device = 0;
            amd_performance_level = "high";
          };
          custom = {
            start = "${pkgs.libnotify}/bin/notify-send 'GameMode started'";
            end = "${pkgs.libnotify}/bin/notify-send 'GameMode ended'";
          };
        };
      };

      users.users.michael = {
        extraGroups = [
          "gamemode"
        ];
      };

      services.supergfxd = {
        enable = true;
        settings = {
          # mode= "VFIO";
          vfio_enable = true;
        };
      };

      # Enable KVMFR for winows VM
      virtualisation = {
        vfio.enable = false;
        kvmfr = {
          enable = false;
          shm = {
            enable = true;
            size = 64;
            user = "michael";
            group = "libvirtd";
            mode = "0666";
          };
        };
      };
    };
}
