{ ... }:
let
  sopsFile = ./kubeconfig-andromeda.sops.yaml;
in
{
  flake.nixosModules.k8s-cluster-administration =
    { ... }:
    {
      sops.secrets = {
        K3S_ANDROMEDA_CA = { inherit sopsFile; };
        K3S_ANDROMEDA_CERT = { inherit sopsFile; };
        K3S_ANDROMEDA_KEY = { inherit sopsFile; };
      };
    };
}
