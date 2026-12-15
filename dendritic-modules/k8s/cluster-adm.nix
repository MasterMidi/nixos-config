{ self, ... }:
{
  flake.nixosModules.k8s-cluster-administration =
    { config, pkgs, ... }:
    {
      sops.templates.kubeconfig-andromeda = {
        owner = "michael";
        mode = "0600";
        file = (pkgs.formats.yaml { }).generate "kubeconfig-andromeda.yaml" {
          apiVersion = "v1";
          kind = "Config";
          current-context = "default";
          clusters = [
            {
              name = "default";
              cluster = {
                certificate-authority-data = config.sops.placeholder.K3S_ANDROMEDA_CA;
                server = "https://andromeda:6443";
              };
            }
          ];
          users = [
            {
              name = "default";
              user = {
                client-certificate-data = config.sops.placeholder.K3S_ANDROMEDA_CERT;
                client-key-data = config.sops.placeholder.K3S_ANDROMEDA_KEY;
              };
            }
          ];
          contexts = [
            {
              name = "default";
              context = {
                cluster = "default";
                user = "default";
              };
            }
          ];
        };
      };
    };

  flake.homeModules.k8s-cluster-administration =
    {
      config,
      osConfig,
      pkgs,
      ...
    }:
    {
      imports = [ self.homeModules.kubectl ];

      home.packages = [ pkgs.k9s ];
      home.shellAliases.k = "kubecolor";

      programs.kubecolor = {
        enable = true;
        enableAlias = true;
      };

      programs.kubectl = {
        enable = true;
        kubeconfig = "${config.home.homeDirectory}/.kube/config:${osConfig.sops.templates.kubeconfig-andromeda.path}";
      };
    };
}
