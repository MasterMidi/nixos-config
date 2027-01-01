# Kubernetes: ConfigMap/Secret changes need a pod restart

Deploying updated ConfigMap or Secret content does NOT update a running pod in
these cases:

- **subPath volume mounts**: kubelet never updates subPath-mounted files, so a
  pod keeps the old file content until it is recreated.
- **env vars via valueFrom.secretKeyRef / configMapKeyRef**: env is resolved at
  container start; secret/key changes do not propagate.

Plain (non-subPath) volume mounts of Secrets/ConfigMaps DO update eventually
(kubelet sync period, up to ~2 min), but apps that read files only at startup
still need a restart.

Lesson: after any deploy that changes ConfigMap/Secret content consumed via
subPath mounts or env refs, run `kubectl rollout restart deployment/<name>`
(or add a checksum/config annotation on the pod template so the rollout happens
automatically, e.g. a hash of the config as a pod annotation). Verify the new
value is actually live (e.g. authenticated API query) rather than assuming the
deploy applied it.
