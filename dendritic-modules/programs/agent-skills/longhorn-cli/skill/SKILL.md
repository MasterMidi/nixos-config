---
name: longhorn-cli
description: Operate and troubleshoot Longhorn storage on Kubernetes — preflight checks, node dependency installs, replica inspection and export, volume trim, snapshot checksums.
allowed-tools: Bash(longhornctl:*)
---

# Longhorn operations with longhornctl

`longhornctl` is the remote half of the Longhorn CLI: run it from a machine with
cluster-admin kubeconfig (it resolves `--kubeconfig`/`KUBECONFIG` like kubectl).
Most commands deploy a temporary DaemonSet in the `longhorn-system` namespace
running the `longhornio/longhorn-cli` image; the in-cluster `longhornctl-local`
does the node-local work, results are collected per node, then the DaemonSet is
deleted again.

## Quick start

```bash
# verify the cluster meets Longhorn's node requirements
longhornctl check preflight
# install what is missing on every node (iscsid, NFS, kernel modules, ...)
longhornctl install preflight
# confirm the fix; some OSes need a reboot between install and check
longhornctl check preflight
```

## Commands

### Preflight

```bash
# read-only verification of iscsid, NFS4 support, required packages and modules
longhornctl check preflight
# SPDK data-plane checks (packages, modules, huge pages, PCI devices)
longhornctl check preflight --enable-spdk --huge-page-size 2048
# install node dependencies; a reboot may be requested:
#   warn:
#   - Need to reboot the system and execute longhornctl install preflight again
longhornctl install preflight
# abort an in-flight preflight install
longhornctl install preflight stop
```

### Volumes and replicas

```bash
# list replica data directories on the nodes — directory names, not Replica
# custom resource names
longhornctl get replica
# filter by volume, or by replica data directory name
longhornctl get replica --volume-name pvc-48a6457d-585e-423b-b530-bbc68a5f948a
longhornctl get replica --name pvc-48a6457d-585e-423b-b530-bbc68a5f948a-0e2603a7
# reclaim space from deleted data on a volume
longhornctl trim volume --name pvc-48a6457d-585e-423b-b530-bbc68a5f948a
# trigger on-demand snapshot checksum calculation for a volume
longhornctl checksum volume --name pvc-48a6457d-585e-423b-b530-bbc68a5f948a
```

### Data recovery

```bash
# mount a replica's data into a host directory via the Longhorn engine,
# e.g. when Longhorn itself is unavailable
longhornctl export replica --name pvc-48a6457d-585e-423b-b530-bbc68a5f948a-0e2603a7 --target-dir /tmp/export
# terminate the exporter when done (same flags as the export)
longhornctl export replica --name pvc-48a6457d-585e-423b-b530-bbc68a5f948a-0e2603a7 --target-dir /tmp/export stop
```

### Misc

```bash
longhornctl version
# regenerate the cobra markdown docs shipped in references/
longhornctl doc
```

## Global options

Inherited by every subcommand:

```bash
      --kubeconfig string          Kubernetes config path (or KUBECONFIG)
      --namespace string           namespace for the DaemonSet (default "longhorn-system")
      --image string               image containing longhornctl-local
      --image-pull-secret string   registry credentials for pulling that image
      --image-registry string      rewrite the registry of all images
      --node-selector string       key=value pairs selecting target nodes
      --tolerations string         DaemonSet pod tolerations
  -l, --log-level string           trace|debug|info|warn|error|fatal|panic
```

## Workflow notes

- Run `check preflight` before and after any Longhorn install or upgrade; it is
  read-only. `info` lines pass, `warn`/`error` lines are action items.
- `install preflight` changes nodes: installs packages, starts services. Some
  OSes (e.g. SLE Micro) need a reboot, then a second run probes modules,
  starts services and configures tools.
- `trim volume` and `checksum volume` take the volume name (the PVC-derived
  `pvc-...` name); `get replica` and `export replica` take the replica data
  directory name. Find the latter first with `longhornctl get replica`.
- For anything outside this CLI (deploying/upgrading Longhorn itself, PVCs,
  snapshots, engine upgrade), use kubectl against the `longhorn` custom
  resources; this tool covers node prep, verification, and recovery.

## References

The `references/` directory carries the cobra-generated command documentation
for this exact CLI version — one file per command:

* [references/longhornctl_check_preflight.md](references/longhornctl_check_preflight.md)
* [references/longhornctl_install_preflight.md](references/longhornctl_install_preflight.md)
* [references/longhornctl_install_preflight_stop.md](references/longhornctl_install_preflight_stop.md)
* [references/longhornctl_get_replica.md](references/longhornctl_get_replica.md)
* [references/longhornctl_trim_volume.md](references/longhornctl_trim_volume.md)
* [references/longhornctl_checksum_volume.md](references/longhornctl_checksum_volume.md)
* [references/longhornctl_export_replica.md](references/longhornctl_export_replica.md)
* [references/longhornctl_export_replica_stop.md](references/longhornctl_export_replica_stop.md)
* [references/longhornctl_global-options.md](references/longhornctl_global-options.md)
