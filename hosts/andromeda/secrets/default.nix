{ config, ... }:
{
  sops = {
    defaultSopsFile = ./secrets.sops.yaml;
    secrets = {

      AIRVPN_WIREGUARD_PRIVATE_KEY = {
        owner = config.users.users.michael.name;
        group = config.users.groups.users.name;
      };
      AIRVPN_WIREGUARD_PRESHARED_KEY = {
        owner = config.users.users.michael.name;
        group = config.users.groups.users.name;
      };
      PANGOLIN_NEWT_SECRET = {
        owner = config.users.users.michael.name;
        group = config.users.groups.users.name;
      };
      NCPS_SECRET_KEY = {
        owner = "ncps";
        group = "ncps";
        restartUnits = [ "ncps.service" ];
      };
    };
  };
}
