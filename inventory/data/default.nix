{
  config = {
    hosts = import ./hosts.nix;
    networks = import ./networks.nix;
    domains = import ./domains.nix;
    storage = import ./storage.nix;
    maintenance = import ./maintenance.nix;
    meta = import ./meta.nix;
  };
}
