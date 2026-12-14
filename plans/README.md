# Infrastructure Plans

These plans describe the next stages of the Terranix setup. They are ordered
because later plans depend on the state and outputs established by earlier
ones.

1. [Remote OpenTofu state](./01-remote-opentofu-state.md)
2. [Hetzner infrastructure for aether](./02-hetzner-aether-infrastructure.md)

Alternative to plan 4: [NetBird VPN mesh only](./04a-netbird-vpn-mesh.md)

(Plan 3, the infrastructure deployment bridge, is done: the fleet inventory
it proposed now lives in `inventory/` exposed as `flake.inventory`, documented
in AGENTS.md.)

Operational plans (unnumbered, independent):

- [Andromeda crash investigation](./andromeda-crash-investigation.md)
- [Repairing corrupt Longhorn volumes](./longhorn-volume-repair.md)

The intended ownership boundaries are:

- Terranix provisions resources exposed through external APIs.
- NixOS configures machines after they exist.
- EasyKubenix manages resources inside the Kubernetes cluster.
- deploy-rs activates subsequent NixOS generations.
- SOPS stores credentials; OpenTofu state must not be treated as a secret
  store.
