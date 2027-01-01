# RB-2o investigation — legacy andromeda sops cleanup — 2027-01-02

Read-only investigation for runbook item RB-2o ("Legacy sops cleanup", NC-12
rescan). No secret values appear in this note — key names, paths and counts
only. Run from meridian in the main checkout `/etc/nixos`.

## Scope source

- fix-plan.md RB-2o row: public-but-not-live andromeda sops values
  (`BAZARR_API_KEY`, `AUTHENTIK_SECRET_KEY`, other dead-podman keys) —
  rotate or remove during cleanup.
- RB-2h progress note: legacy andromeda `PROWLARR_API_KEY` feeds only dead
  code (cross-seed.nix commented out) — deferred to RB-2o.
- Rescan `rb1-rescan-2026-12-27.md` §3b: `BAZARR_API_KEY` +
  `AUTHENTIK_SECRET_KEY` public-but-not-live (legacy podman material).
  §3a's 8 live exposures are all handled by RB-2f..RB-2n (done/accepted).

## Method

1. Decrypted key inventory of `hosts/andromeda/secrets/secrets.sops.yaml`
   (31 keys) + `attic.sops.env` (1 key: `ATTIC_SERVER_TOKEN_RS256_SECRET_BASE64`).
2. Cross-referenced every key against all repo files (nix/yaml/env/toml/json),
   excluding the sops files themselves and docs/security.
3. Established the live import chain: `hosts/andromeda/default.nix` imports
   `./containers` → `containers/default.nix` imports ONLY `newt.nix`,
   `qbit/` (→ `qbit.nix` only; `cross-seed.nix` commented out) and
   `searxng.nix`; plus `./secrets`, `./ncps.nix`, `./home-assistant.nix`.
   All other `containers/*.nix` files are dead code (not imported anywhere;
   k8s/cluster.nix references are the separate `k8s/<name>.nix` files).
4. Live host check (read-only, ssh andromeda): running podman containers =
   `mediaserver-newt` (Up 7d) + `mediaserver-searxng` (Up 7d) only;
   `podman ps -a` shows no other containers (no stopped drift).
   `ncps.service` = active. `/run/secrets/` contains 28 of the legacy keys
   (all declared in `secrets/default.nix`); `BAZARR_API_KEY`,
   `IRC_PASSWORD_DIGITALCORE`, `IRC_PASSWORD_MILKIE` are NOT deployed
   (never declared).

## Classification of the 31 keys in secrets.sops.yaml

### LIVE — keep (4) — updated after user question

| Key | Consumer | Evidence |
|---|---|---|
| `PANGOLIN_NEWT_SECRET` | `containers/newt.nix` (live container, pangolin site ip881cnfiwkx3g2) | container Up 7d; RB-2k: not exposed |
| `NCPS_SECRET_KEY` | `ncps.nix` (imported) | `ncps.service` active |
| `AIRVPN_WIREGUARD_PRIVATE_KEY` + `AIRVPN_WIREGUARD_PRESHARED_KEY` | **LIVE via k8s hostPath**: `k8s/qbittorrent.nix:119` mounts hostPath `/var/run/secrets/rendered/WIREGUARD_AIRVPN_CONF` into the k8s qbittorrent pod, which is Running on node andromeda; that file is rendered on the host by `sops.templates.WIREGUARD_AIRVPN_CONF` in `containers/qbit/qbit.nix` from these two andromeda sops keys | user question 2027-01-02; file exists on andromeda (393 bytes, rendered 2027-01-01 20:59); pod `qbittorrent-6564dc7455-mgf7z` Running 7d22h on andromeda. Removing keys+template would break the pod on next restart. KEEP keys + template. |

Correction log: initial classification marked the AirVPN keys "decision
point" (template looked unused because the podman qbit container is
commented out). User asked about `k8s/qbittorrent.nix:119` — verified the
hostPath chain above. Lesson: k8s hostPath mounts into host-rendered sops
templates create live dependencies on otherwise-dead host config; always
grep k8s/ for `/run/secrets` hostPaths before classifying host sops keys as
dead. (Side observation, out of RB-2o scope: k8s sops keys
`airvpn_qbittorrent_wg_*` appear unreferenced — the qbittorrent pod uses
the hostPath file instead; candidate for a future k8s sops cleanup pass.
`k8s/bitmagnet.nix` uses its own k8s-sops `airvpn_bitmagnet_wg_*` keys,
independent of the andromeda file.)

### Decision points — resolved at gate 2027-01-02

- `AIRVPN_WIREGUARD_PRIVATE_KEY` + `AIRVPN_WIREGUARD_PRESHARED_KEY`:
  **KEEP** — live via the k8s qbittorrent hostPath chain (see above).
- `ATTIC_SECRET_BASE64` (in `attic.sops.env`): **REMOVE** — user-approved;
  zero consumers repo-wide, attic retired in favor of ncps. Remove
  declaration in `secrets/default.nix` + delete `attic.sops.env`.

### Clear dead — remove (26)

Deployed to `/run/secrets` but referenced only by non-imported dead code (23):
`AUTHENTIK_POSTGRES_PASSWORD`, `AUTHENTIK_SECRET_KEY`,
`BITMAGNET_POSTGRES_PASSWORD`, `CROSS_SEED_PRIVATE_API_KEY`,
`CROSS_SEED_PRIVATE_APPRISE_KEY`, `IMMICH_POSTGRES_PASSWORD`,
`JELLYFIN_MEILISEARCH_MASTER_KEY`, `JELLYFIN_TCM_API_KEY`,
`KARAKEEP_MEILISEARCH_MASTER_KEY`, `KARAKEEP_OAUTH_CLIENT_SECRET`,
`KARAKEEP_SECRET`, `MEALIE_OIDC_CLIENT_SECRET`,
`OPEN_WEBUI_OIDC_CLIENT_SECRET`, `PREFETCHARR_JELLYFIN_API_KEY`,
`PROWLARR_API_KEY`, `QBITMANAGE_GOTIFY_KEY`, `QBIT_PRIVATE_PASSWORD`,
`QBIT_PUBLIC_PASSWORD`, `RADARR_API_KEY`, `RECYCLARR_APPRISE_KEY`,
`SONARR_API_KEY`, `TMDB_API_KEY`, `UPTIME_KUMA_PASSWORD`

In sops file only, never deployed (3):
`BAZARR_API_KEY`, `IRC_PASSWORD_DIGITALCORE`, `IRC_PASSWORD_MILKIE`

Notes:
- `SONARR_API_KEY` andromeda copy holds the NEW live sonarr key (RB-2g
  updated both copies) but feeds only dead podman code; live consumers use
  k8s sops. Removal safe.
- `IMMICH_POSTGRES_PASSWORD` andromeda copy feeds only dead `immich.nix`;
  live value is in k8s sops (rotated RB-2i). Removal safe either way.
- `PROWLARR_API_KEY` removal completes the RB-2h deferral.
- `BAZARR_API_KEY` + `AUTHENTIK_SECRET_KEY` removal addresses rescan §3b
  directly (the RB-2o mandate).
- Post-RB-1, public exposure of these values is limited to accepted
  residuals (18 PR refs + 1 stale remote branch); removal is hygiene and
  closes the runbook item.

## Proposed pass diff (pending user gate)

1. `hosts/andromeda/secrets/secrets.sops.yaml` — remove the approved keys
   (user edits via `sops`, or agent via decrypt→filter→re-encrypt pipe with
   value-agnostic before/after key-list verify).
2. `hosts/andromeda/secrets/default.nix` — remove matching `sops.secrets`
   declarations.
3. If AIRVPN removed: `hosts/andromeda/containers/qbit/qbit.nix` — delete
   the `sops.templates.WIREGUARD_AIRVPN_CONF` block.
4. If ATTIC removed: delete `hosts/andromeda/secrets/attic.sops.env` +
   declaration.
5. Bookkeeping: fix-plan.md RB-2o row + progress log; findings.json NC-12
   `status_note`.

Verification: `jj st && nix run .#validate` (195/195) +
`nixos-rebuild dry-build --flake .#andromeda` rc=0; post-deploy (dply):
`/run/secrets` no longer lists removed keys; newt container, ncps.service,
searxng still healthy.

Rollback: `jj abandon` (pre-apply) / `nixos-rebuild switch --rollback`
(post-apply); previous sops file content recoverable from jj history.
