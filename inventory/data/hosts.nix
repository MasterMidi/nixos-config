{
  aether = {
    system = "x86_64-linux";
    role = "server";
    description = "Hetzner Cloud VPS: public entrypoint (mail, VPNs, tunnel, vaultwarden).";
    public = {
      ipv4 = "138.199.154.23";
      ipv6 = "2a01:4f8:c17:3c6f::1";
      ipv6Prefix = "2a01:4f8:c17:3c6f::/64";
    };
    deploy.hostname = "aether";
    tags = [
      "mail"
      "netbird-server"
      "headscale"
      "pangolin"
      "restic"
    ];
    services = [
      "mail"
      "tunnel"
      "netbird"
      "headscale"
      "vaultwarden"
    ];
  };

  andromeda = {
    system = "x86_64-linux";
    role = "server";
    description = "Home server: k3s server node, media stack, ncps binary cache.";
    lanIPv4 = "192.168.1.139"; # static reservation
    deploy.hostname = "andromeda";
    tags = [
      "k3s-server"
      "media"
      "binary-cache"
      "restic-client"
    ];
    services = [
      "autobrr"
      "bitmagnet"
      "gotify"
      "homarr"
      "immich"
      "jellyfin"
      "jellyseerr"
      "karakeep"
      "kuma"
      "mealie"
      "penpot"
      "prowlarr"
      "radarr"
      "search"
      "sonarr"
      "status"
    ];
  };

  zenith = {
    system = "x86_64-linux";
    role = "desktop";
    description = "Main workstation (ROCm/gaming); remote Nix builder for the fleet.";
    # Static tailscale address
    tailscaleIPv4 = "100.109.203.141";
    deploy.hostname = "zenith";
    tags = [
      "builder"
      "desktop"
      "gpu-rocm"
      "storagebox-manual"
    ];
  };

  meridian = {
    system = "x86_64-linux";
    role = "desktop";
    description = "Secondary workstation; managed locally, no deploy-rs node.";
    tags = [
      "desktop"
      "storagebox-manual"
    ];
  };

  hyperion = {
    system = "x86_64-linux";
    role = "desktop";
    description = "WSL2 (nixos-wsl) machine for work.";
    tags = [ "wsl" ];
  };

  voyager = {
    system = "aarch64-linux";
    role = "server";
    description = "Raspberry Pi 3: openthread border router for Home Assistant.";
    lanIPv4 = "192.168.1.120";
    deploy.hostname = "voyager";
    tags = [
      "raspi3"
      "openthread"
      "home-assistant"
    ];
  };

  callisto = {
    system = "aarch64-linux";
    role = "server";
    description = "Raspberry Pi 5.";
    deploy.hostname = "callisto";
    tags = [ "raspi5" ];
  };

  pyxis = {
    system = "x86_64-linux";
    role = "iso";
    description = "Live installer ISO; not deployed anywhere.";
    tags = [ "installer" ];
  };

}
