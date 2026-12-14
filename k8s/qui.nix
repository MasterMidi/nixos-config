{ lib, inventory, ... }:
let
  app = "qui";
in
{
  kubernetes.resources.media-stack = {
    Secret."${app}-secret" = {
      stringData = {
        QUI_OIDC_CLIENT_SECRET = "{{ secrets.qui_oidc_client_secret }}";
      };
    };

    PersistentVolumeClaim."${app}-config" = {
      spec = {
        accessModes = [ "ReadWriteOnce" ];
        storageClassName = "longhorn-database";
        resources.requests.storage = "2Gi";
      };
    };

    Service.${app} = {
      spec = {
        ports = lib.mkNamedList {
          http = {
            port = 7476;
            targetPort = 7476;
          };
        };
        selector = { inherit app; };
      };
    };
    Deployment.${app} = {
      spec = {
        replicas = 1;
        strategy.type = "Recreate";
        selector.matchLabels = { inherit app; };
        template = {
          metadata.labels = { inherit app; };
          spec = {
            containers = lib.mkNamedList {
              qui = {
                image = "ghcr.io/autobrr/qui:v1.34.0";
                ports = lib.mkNamedList {
                  http.containerPort = 7476;
                };
                env = lib.mkNamedList {
                  QUI__OIDC_ENABLED.value = "true";
                  QUI__OIDC_ISSUER.value = "https://${inventory.domains.services.oidc.fqdn}";
                  QUI__OIDC_CLIENT_ID.value = "680fb325-335c-45fc-844e-a6acfc7b18b5";
                  QUI__OIDC_CLIENT_SECRET.valueFrom.secretKeyRef = {
                    name = "${app}-secret";
                    key = "QUI_OIDC_CLIENT_SECRET";
                  };
                  QUI__OIDC_REDIRECT_URL.value = "https://${inventory.domains.services.qbit.fqdn}/api/auth/oidc/callback";
                  QUI__CORS_ALLOWED_ORIGINS.value = "https://${inventory.domains.services.qbit.fqdn}";
                };
                volumeMounts = lib.mkNamedList {
                  config.mountPath = "/config";
                  storage.mountPath = "/storage";
                };
              };
            };
            volumes = lib.mkNamedList {
              config.persistentVolumeClaim.claimName = "${app}-config";
              storage.hostPath = {
                path = "/mnt/hdd";
                type = "DirectoryOrCreate";
              };
            };
          };
        };
      };
    };
  };
}
