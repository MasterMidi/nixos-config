# Verify liveness before deleting "dead" config

When cleaning up declarative config that appears unused (dead code, legacy
secret keys, retired services), do not classify liveness by import chains or
reachability analysis alone. Verify by runtime evidence AND out-of-band
consumers:

1. **Import/reachability analysis** (necessary but not sufficient): trace
   what actually imports/references the config.
2. **Out-of-band consumers**: grep orchestrator/cluster manifests for
   hostPath-style mounts into host-rendered files. Concrete case: NixOS sops
   secrets looked dead (their only referencing NixOS file was not imported),
   but a Kubernetes workload manifest mounted a hostPath
   (`/var/run/secrets/rendered/<TEMPLATE>`) that the host renders from
   those very secrets via a sops template — the keys were live. Always grep
   k8s/orchestrator manifests for references into host paths
   (`/run/secrets`, rendered template dirs) before deleting host-side
   secret material.
3. **Runtime evidence on the target host**: list running containers/pods and
   what they mount; check which rendered files exist and their timestamps;
   check active systemd units. "Not imported" does not mean "not consumed".
4. **Treat user review questions as liveness signals**: a user asking "is it
   not used from X?" during a cleanup gate frequently points at a real
   dependency the analysis missed — investigate before proceeding.

Also: when editing sops files agent-side, prefer in-place edits via a custom
$EDITOR script (preserves key groups/metadata) over decrypt-filter-reencrypt
pipes, and verify value-agnostically (hash-compare kept values pre/post,
never print values).
