# Kubernetes (EasyKubenix)

Cluster manifests built by easykubenix as flake outputs: `default.nix` wires the
build (`nix run .#validate`, `nix run .#deploy`), `cluster.nix` imports
one file per service, and each `<service>.nix` holds that service's resources.

- Pattern: one service per file, imported from `cluster.nix`; get FQDNs, hosts
  and networks from `specialArgs.inventory` (`inventory/data/domains.nix`) —
  never hardcode them.
- Cluster secrets are SOPS-encrypted (`secrets.sops.yaml`) and injected via
  `kluctl.deployment.vars`.
- Verify every image and resource name with the NixOS MCP server (channel
  "unstable").

Read the root `AGENTS.md` first.
