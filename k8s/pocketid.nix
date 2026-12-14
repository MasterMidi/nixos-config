{ lib, inventory, ... }:
let
  app = "pocket-id";
  image = "ghcr.io/pocket-id/pocket-id:v2.19.1";
  port = 1411;
in
{
  kubernetes.resources.media-stack = {
    Secret."${app}-secret" = {
      stringData = {
        MAXMIND_LICENSE_KEY = "{{ secrets.maxmind_license_key }}";
        ENCRYPTION_KEY = "{{ secrets.pocketid_encryption_key }}";
      };
    };

    PersistentVolumeClaim."${app}-data" = {
      spec = {
        accessModes = [ "ReadWriteOnce" ];
        storageClassName = "longhorn-database";
        resources.requests.storage = "1Gi";
      };
    };

    Service.${app} = {
      spec = {
        ports = lib.mkNamedList {
          http = {
            inherit port;
            targetPort = port;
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
              ${app} = {
                inherit image;

                env = lib.mkNamedList {
                  APP_URL.value = "https://${inventory.domains.services.oidc.fqdn}";
                  TRUST_PROXY.value = "true";
                  PUID.value = "1000";
                  PGID.value = "100";

                  ENCRYPTION_KEY = {
                    valueFrom.secretKeyRef = {
                      name = "${app}-secret";
                      key = "ENCRYPTION_KEY";
                    };
                  };
                  MAXMIND_LICENSE_KEY = {
                    valueFrom.secretKeyRef = {
                      name = "${app}-secret";
                      key = "MAXMIND_LICENSE_KEY";
                    };
                  };
                };

                ports = lib.mkNamedList {
                  http.containerPort = port;
                };

                volumeMounts = lib.mkNamedList {
                  data.mountPath = "/app/data";
                };
              };
            };

            volumes = lib.mkNamedList {
              data.persistentVolumeClaim.claimName = "${app}-data";
            };
          };
        };
      };
    };
  };
}
