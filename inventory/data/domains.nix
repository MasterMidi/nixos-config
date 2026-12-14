{
  zones = {
    primary = "mgrlab.dk";
    personal = "michael-graversen.dk";
  };

  # The personal zone's apex website is hosted externally (legacy web hoster).
  externalPersonalApexIPv4 = "93.191.156.253";

  services = {
    mail = {
      fqdn = "mail.mgrlab.dk"; # stalwart
      hosts = [ "aether" ];
    };
    tunnel = {
      fqdn = "tunnel.mgrlab.dk"; # pangolin dashboard / gerbil entrypoint
      hosts = [ "aether" ];
    };
    netbird = {
      fqdn = "netbird.mgrlab.dk";
      hosts = [ "aether" ];
    };
    headscale = {
      fqdn = "vpn.mgrlab.dk";
      hosts = [ "aether" ];
    };
    headscaleBaseDomain = {
      fqdn = "ts.mgrlab.dk";
      hosts = [ "aether" ];
    };
    vaultwarden = {
      fqdn = "vaultwarden.mgrlab.dk";
      hosts = [ "aether" ];
    };

    oidc = {
      fqdn = "oidc.mgrlab.dk"; # pocketid IdP
      hosts = [ "k8s" ];
    };
    dawarich = {
      fqdn = "dawarich.mgrlab.dk";
      hosts = [ "k8s" ];
    };
    paperless = {
      fqdn = "paperless.mgrlab.dk";
      hosts = [ "k8s" ];
    };
    qbit = {
      fqdn = "qbit.mgrlab.dk"; # qui (qbit webui)
      hosts = [ "k8s" ];
    };
    share = {
      fqdn = "share.mgrlab.dk"; # pingvin share
      hosts = [ "k8s" ];
    };
    trek = {
      fqdn = "trek.mgrlab.dk";
      hosts = [ "k8s" ];
    };

    homarr = {
      fqdn = "homarr.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    kuma = {
      fqdn = "kuma.mgrlab.dk"; # uptime kuma
      hosts = [ "andromeda" ];
    };
    status = {
      fqdn = "status.mgrlab.dk"; # uptime kuma status page
      hosts = [ "andromeda" ];
    };
    search = {
      fqdn = "search.mgrlab.dk"; # searxng
      hosts = [ "andromeda" ];
    };
    jellyfin = {
      fqdn = "jellyfin.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    jellyseerr = {
      fqdn = "jellyseerr.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    gotify = {
      fqdn = "gotify.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    karakeep = {
      fqdn = "karakeep.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    mealie = {
      fqdn = "mealie.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    penpot = {
      fqdn = "penpot.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    immich = {
      fqdn = "immich.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    autobrr = {
      fqdn = "autobrr.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    prowlarr = {
      fqdn = "prowlarr.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    radarr = {
      fqdn = "radarr.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    sonarr = {
      fqdn = "sonarr.mgrlab.dk";
      hosts = [ "andromeda" ];
    };
    bitmagnet = {
      fqdn = "bitmagnet.mgrlab.dk";
      hosts = [
        "andromeda"
        "k8s"
      ];
    };
  };
}
