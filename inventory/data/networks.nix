{
  lan = {
    cidr = "192.168.1.0/24";
    description = "Home LAN";
  };

  tailscale = {
    cidr = "100.64.0.0/10";
    description = "Headscale-managed tailnet (headscale runs on aether)";
  };

  pangolin = {
    cidr = "100.89.137.0/20";
    description = "Pangolin/gerbil wireguard tunnels";
    gerbilStartPort = 51820;
  };

  k3s = {
    description = "The single k3s cluster (server: andromeda)";
    podCIDR = "10.42.0.0/16";
    serviceCIDR = "10.43.0.0/16";
    apiPort = 6443;
    serverHost = "andromeda";
  };

  netbird = {
    clientPort = 51821;
    clientInterface = "nb-mgrlab";
  };

  compose = {
    bitmagnet = "10.89.100.0/24";
    mealie = "10.89.50.0/24";
  };
}
