{ lib, ... }:
let
  app = "subgen";

  image = "docker.io/mccloud/subgen:latest";
  port = 9000;
in
{
  kubernetes.resources.media-stack = {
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
            runtimeClassName = "nvidia";
            containers = lib.mkNamedList {
              ${app} = {
                inherit image;

                resources.limits."nvidia.com/gpu" = 1;

                env = lib.mkNamedList {

                  TRANSCRIBE_DEVICE.value = "cuda";
                  WHISPER_MODEL.value = "large-v3";
                  CONCURRENT_TRANSCRIPTIONS.value = "2";

                  # JELLYFINSERVER.value = "http://jellyfin:8096";

                  # Path Mapping (Crucial for Webhooks)
                  # USE_PATH_MAPPING.value = "True";
                  # PATH_MAPPING_FROM.value = "/tv|/movies";
                  # PATH_MAPPING_TO.value = "/tv|/movies";

                };

                ports = lib.mkNamedList {
                  http.containerPort = port;
                };

                volumeMounts = lib.mkNamedList {

                  models.mountPath = "/subgen/models";
                };
              };
            };
            volumes = lib.mkNamedList {
              media.hostPath = {
                path = "/mnt/hdd/media";
                type = "Directory";
              };
              models.hostPath = {
                path = "/mnt/ssd/services/subgen/models";
                type = "DirectoryOrCreate";
              };
            };
          };
        };
      };
    };
  };
}
