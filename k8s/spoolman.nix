{ lib, ... }:
let
  app = "spoolman";
  namespace = app;
  appPort = 8000;

  versions = {
    spoolman = "0.27.1";
    postgres = "17-alpine";
  };

  images = {
    spoolman = "ghcr.io/donkie/spoolman:${versions.spoolman}";
    postgres = "docker.io/library/postgres:${versions.postgres}";
  };

  commonLabels = {
    "app.kubernetes.io/name" = app;
    "app.kubernetes.io/instance" = app;
    "app.kubernetes.io/part-of" = app;
    "app.kubernetes.io/managed-by" = "easykubenix";
  };
  labelsFor = component: commonLabels // { "app.kubernetes.io/component" = component; };
  versionedLabelsFor =
    component: version: labelsFor component // { "app.kubernetes.io/version" = version; };
  selectorFor = component: {
    "app.kubernetes.io/name" = app;
    "app.kubernetes.io/instance" = app;
    "app.kubernetes.io/component" = component;
  };

  postgresProbe = {
    exec.command = [
      "sh"
      "-c"
      "pg_isready -U spoolman -d spoolman"
    ];
    periodSeconds = 10;
    timeoutSeconds = 10;
    failureThreshold = 5;
  };
  # Spoolman serves a liveness payload on /api/v1/health
  # ({"status": "healthy"}), so a plain HTTP probe suffices.
  webProbe = {
    httpGet = {
      path = "/api/v1/health";
      port = appPort;
    };
    periodSeconds = 10;
    timeoutSeconds = 10;
    failureThreshold = 30;
  };
in
{
  kubernetes.resources.none.Namespace.${namespace}.metadata.labels = commonLabels;

  kubernetes.resources.${namespace} = {
    Secret."${app}-secrets" = {
      metadata.labels = labelsFor "configuration";
      type = "Opaque";
      stringData = {
        POSTGRES_PASSWORD = "{{ secrets.spoolman_postgres_password }}";
      };
    };

    # The database lives on longhorn-database like every other postgres
    # instance in the cluster: replicas on tagged SSD disks and daily
    # backups to the Hetzner Storage Box via the RecurringJob selected
    # by that StorageClass (daily-backup, retain 7).
    PersistentVolumeClaim."${app}-postgres-data" = {
      metadata.labels = labelsFor "database";
      spec = {
        accessModes = [ "ReadWriteOnce" ];
        storageClassName = "longhorn-database";
        resources.requests.storage = "10Gi";
      };
    };

    Service."${app}-postgres" = {
      metadata.labels = versionedLabelsFor "database" versions.postgres;
      spec = {
        selector = selectorFor "database";
        ports = lib.mkNamedList {
          postgres = {
            port = 5432;
            targetPort = 5432;
          };
        };
      };
    };
    Service.${app} = {
      metadata.labels = versionedLabelsFor "web" versions.spoolman;
      spec = {
        selector = selectorFor "web";
        ports = lib.mkNamedList {
          http = {
            port = appPort;
            targetPort = appPort;
          };
        };
      };
    };

    Deployment."${app}-postgres" = {
      metadata.labels = versionedLabelsFor "database" versions.postgres;
      spec = {
        replicas = 1;
        strategy.type = "Recreate"; # Mandatory for RWO volumes
        selector.matchLabels = selectorFor "database";
        template = {
          metadata.labels = versionedLabelsFor "database" versions.postgres;
          spec = {
            automountServiceAccountToken = false;
            containers = lib.mkNamedList {
              postgres = {
                image = images.postgres;
                env = lib.mkNamedList {
                  POSTGRES_USER.value = "spoolman";
                  POSTGRES_DB.value = "spoolman";
                  POSTGRES_PASSWORD.valueFrom.secretKeyRef = {
                    name = "${app}-secrets";
                    key = "POSTGRES_PASSWORD";
                  };
                };
                ports = lib.mkNamedList {
                  postgres.containerPort = 5432;
                };
                startupProbe = postgresProbe // {
                  initialDelaySeconds = 10;
                };
                readinessProbe = postgresProbe;
                livenessProbe = postgresProbe;
                resources = {
                  requests = {
                    cpu = "50m";
                    memory = "128Mi";
                  };
                  limits = {
                    memory = "512Mi";
                  };
                };
                volumeMounts = lib.mkNamedList {
                  data.mountPath = "/var/lib/postgresql/data";
                  dshm.mountPath = "/dev/shm";
                };
              };
            };
            volumes = lib.mkNamedList {
              data.persistentVolumeClaim.claimName = "${app}-postgres-data";
              dshm.emptyDir = {
                medium = "Memory";
                sizeLimit = "256Mi";
              };
            };
          };
        };
      };
    };

    Deployment.${app} = {
      metadata.labels = versionedLabelsFor "web" versions.spoolman;
      spec = {
        replicas = 1;
        strategy.type = "Recreate";
        selector.matchLabels = selectorFor "web";
        template = {
          metadata.labels = versionedLabelsFor "web" versions.spoolman;
          spec = {
            automountServiceAccountToken = false;
            terminationGracePeriodSeconds = 30;
            containers = lib.mkNamedList {
              ${app} = {
                image = images.spoolman;
                env = lib.mkNamedList {
                  TZ.value = "Europe/Copenhagen";
                  SPOOLMAN_HOST.value = "0.0.0.0";
                  SPOOLMAN_PORT.value = toString appPort;
                  SPOOLMAN_LOGGING_LEVEL.value = "INFO";
                  SPOOLMAN_DB_TYPE.value = "postgres";
                  SPOOLMAN_DB_HOST.value = "${app}-postgres";
                  SPOOLMAN_DB_PORT.value = "5432";
                  SPOOLMAN_DB_NAME.value = "spoolman";
                  SPOOLMAN_DB_USERNAME.value = "spoolman";
                  SPOOLMAN_DB_PASSWORD.valueFrom.secretKeyRef = {
                    name = "${app}-secrets";
                    key = "POSTGRES_PASSWORD";
                  };
                };
                ports = lib.mkNamedList {
                  http.containerPort = appPort;
                };
                startupProbe = webProbe // {
                  initialDelaySeconds = 15;
                };
                readinessProbe = webProbe;
                livenessProbe = webProbe;
                resources = {
                  requests = {
                    cpu = "50m";
                    memory = "128Mi";
                  };
                  limits = {
                    memory = "512Mi";
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
