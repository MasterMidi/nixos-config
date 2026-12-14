{ ... }:
{
  flake.nixosModules.k3s-node =
    { pkgs, self, ... }:
    let
      inherit (self) inventory;
      flannelSubnetEnv = pkgs.writeText "flannel-subnet.env" ''
        FLANNEL_NETWORK=${inventory.networks.k3s.podCIDR}
        FLANNEL_SUBNET=10.42.0.1/24
        FLANNEL_MTU=1450
        FLANNEL_IPMASQ=true
      '';
    in
    {
      networking.firewall.allowedTCPPorts = [
        6443 # k3s: required so that pods can reach the API server (running on port 6443 by default)
        10250
        2379 # k3s, etcd clients: required if using a "High Availability Embedded etcd" configuration
        2380 # k3s, etcd peers: required if using a "High Availability Embedded etcd" configuration
      ];
      networking.firewall.allowedUDPPorts = [
        8472 # k3s, flannel: required if using multi-node for inter-node networking
      ];

      networking.firewall.trustedInterfaces = [
        "cni0"
        "flannel.1"
      ];

      boot.kernelModules = [ "vxlan" ];

      boot.kernel.sysctl = {
        "net.ipv4.ip_forward" = 1;
        "net.ipv6.conf.all.forwarding" = 1;
      };

      # ensure we have cgroups https://docs.k3s.io/installation/requirements?os=pi#cgroups
      boot.kernelParams = [
        "cgroup_memory=1"
        "cgroup_enable=memory"
      ];

      services.k3s = {
        enable = true;
        nodeIP = "${inventory.hosts.andromeda.lanIPv4}";
        gracefulNodeShutdown = {
          enable = true;
          shutdownGracePeriod = "1m30s";
          shutdownGracePeriodCriticalPods = "30s";
        };
        extraFlags = [

          "--kubelet-arg=allowed-unsafe-sysctls=net.ipv4.ip_forward,net.ipv6.conf.all.forwarding,net.ipv4.conf.all.src_valid_mark"
          "--flannel-backend=vxlan"
          "--disable-network-policy"

          # "--kube-apiserver-arg=oidc-issuer-url=https://oidc.mgrlab.dk"

        ];
      };

      networking.nameservers = inventory.meta.dnsResolvers;

      networking.dhcpcd.wait = "ipv4";

      # Flannel seems to be missing its subnet.env, envestigate why file is missing, but a workaround for now is to create it manually
      systemd.tmpfiles.rules = [
        "d /run/flannel 0755 root root - -"
        "C /run/flannel/subnet.env 0644 root root - ${flannelSubnetEnv}"
      ];
    };
}
