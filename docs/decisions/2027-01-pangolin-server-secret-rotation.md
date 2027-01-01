# Pangolin server-secret rotation on aether (2027-01)

Date: 2027-01-01. Context: security-patch RB-2l (docs/security/2026-12-25/fix-plan.md).
Pangolin 1.26.0 on aether, quadlet-managed containers (podman-tunnel-pangolin.service,
podman-tunnel-gerbil.service, podman-tunnel-traefik.service), sqlite DB at
/containers/pangolin/config/db/db.sqlite, config.yml sops-rendered from
hosts/aether/secrets/secrets.sops.yaml (PANGOLIN_SERVER_SECRET).

## What the server secret protects

`server.secret` in config.yml is the encryption key for sensitive values stored in
pangolin's database: OIDC IdP configurations (client secrets), license keys,
certificates, 2FA secrets/passkeys. Changing it without re-encrypting the DB leaves
those values undecryptable.

## Correct rotation procedures

1. Documented CLI (docs.pangolin.net/self-host/advanced/container-cli-tool):
   `podman exec tunnel-pangolin pangctl rotate-server-secret --old-secret <old> --new-secret <new>`
   Decrypts all encrypted DB values with the old secret and re-encrypts with the new
   one, and updates the config file. `--force` bypasses the config-file match check
   (only when the old secret is known correct but the config is out of sync).
   Back up the sqlite DB first (`.backup`, not a raw file copy).
2. Dashboard rotation (what was used 2027-01-01): works, but see gotcha (a).

## Gotchas (learned 2027-01-01, incident in fix-plan.md RB-2l)

- (a) The DASHBOARD server-secret rotation CLEARS the OIDC client ID and secret from
  the IdP configuration. Until they are re-entered via the dashboard, SSO login fails
  with the identity provider reporting "The requested OAuth 2.0 Client does not exist"
  and pangolin logging "Redirecting to login at undefined". Normal admin
  username/password login is unaffected. Re-enter the client ID + secret after any
  dashboard rotation. The client secret is not stored in any sops file or the repo -
  keep it in the password manager or be ready to rotate it on the IdP side (PocketID).
- (b) Editing config.yml / the sops value and restarting WITHOUT re-encrypting the DB
  (no pangctl run) leaves DB values undecryptable: "Malformed UTF-8 data" errors on
  certificate retrieval and a broken IdP config. Do not rotate by config edit alone.
- (c) The aether tunnel containers are systemd quadlet-managed. Always restart via
  `systemctl restart podman-tunnel-<name>.service`; `podman restart` conflicts with
  systemd (it auto-recovers, but causes container flapping and needless outages).
- After any pangolin restart, the newt WireGuard tunnel needs ~60s to re-converge;
  transient 502s on tunneled resources during that window are expected.

## Backup note

A pre-repair sqlite backup was taken at
/containers/pangolin/config/db/db.sqlite.pre-secret-repair-2027-01-01 (inside the
restic-backed config dir). Delete it once the rotation is verified end-to-end; the
nightly restic backup of /containers/pangolin/config remains the rolling safety net.
