{
  pkgs,
  lib,
  inventory,
  ...
}:

let
  namespace = "trek";
in
{
  kubernetes.resources.${namespace} = {
    Secret.trek-secret.stringData = {
      ENCRYPTION_KEY = "{{ secrets.trek_encryption_key }}";
      OIDC_CLIENT_SECRET = "{{ secrets.trek_oidc_client_secret }}";
    };

    PersistentVolumeClaim.trek-data = {
      spec = {
        accessModes = [ "ReadWriteOncePod" ];
        storageClassName = "longhorn-database";
        resources.requests.storage = "1Gi";
      };
    };

    PersistentVolumeClaim.trek-uploads = {
      spec = {
        accessModes = [ "ReadWriteOncePod" ];
        storageClassName = "longhorn";
        resources.requests.storage = "1Gi";
      };
    };
  };

  helm.releases.trek = {
    inherit namespace;

    chart = pkgs.fetchHelm {
      repo = "https://chart.liketrek.com";
      chart = "trek";
      version = "5.1.0";
      sha256 = "sha256-O08IwieSa38vsxtofdLsrszPMCvDJ2gYK6Q8bsA0W5E=";
    };

    overrides = [
      (
        object:
        lib.recursiveUpdate object {
          metadata.namespace = namespace;
        }
      )
    ];

    values = {
      existingSecret = "trek-secret";

      env = {
        ALLOW_INTERNAL_NETWORK = "true";
        TREK_PLACES_ENABLED = "false";

        APP_URL = "https://${inventory.domains.services.trek.fqdn}";
        OIDC_ISSUER = "https://${inventory.domains.services.oidc.fqdn}";
        OIDC_CLIENT_ID = "7457823e-612b-4a51-9d71-f32ccdede539";
        OIDC_DISPLAY_NAME = "Pocket ID";
        OIDC_SCOPE = "openid email profile groups";
        OIDC_ADMIN_CLAIM = "groups";
        OIDC_ADMIN_VALUE = "admin";
      };

      persistence = {
        enabled = true;
        data.existingClaim = "trek-data";
        uploads.existingClaim = "trek-uploads";
      };

      resources = {
        limits.memory = "1Gi";
      };
    };
  };
}
