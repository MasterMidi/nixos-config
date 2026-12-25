# NC-10 verification — investigation evidence (security-patch pass 1)

Date: 2026-12-25. Investigator: main agent (security-patch skill, pass 1).
Finding: NC-10 (critical) — "easykubenix Secret stringData blocks with literal
secret values committed in the working tree".

## Question

Are the values flagged by NC-10 real plaintext literals, or kluctl templates?

## Method

1. Pattern scan over every `k8s/*.nix`: each assignment whose key looks
   secret-related (password/secret/token/key/cookie/username/auth) is classified
   as TEMPLATE (`"{{ secrets.<key> }}"`) or NON-TEMPLATE. No values are printed;
   non-template values are recorded as lengths only.
2. Every template reference is checked for key existence in the sops-encrypted
   `k8s/secrets.yaml` (key names only; the file is never decrypted).
3. Wiring check: `k8s/cluster.nix` declares `kluctl.deployment.vars` with
   `file = ./secrets.yaml; targetPath = "secrets";`, so `{{ secrets.<key> }}`
   placeholders are rendered at deploy time from the encrypted file.

## Results

- Template assignments: **27**
- Non-template assignments: **5** (see table; none are secret values)
- Keys present in `k8s/secrets.yaml`: 33; template refs missing from it: 0

| file:line | key | class | reference / length |
|---|---|---|---|
| `k8s/bitmagnet.nix:20` | `AIRVPN_WIREGUARD_PRIVATE_KEY` | TEMPLATE | `{{ secrets.airvpn_bitmagnet_wg_private_key }}` |
| `k8s/bitmagnet.nix:21` | `AIRVPN_WIREGUARD_PRESHARED_KEY` | TEMPLATE | `{{ secrets.airvpn_bitmagnet_wg_preshared_key }}` |
| `k8s/bitmagnet.nix:22` | `POSTGRES_PASSWORD` | TEMPLATE | `{{ secrets.bitmagnet_postgres_password }}` |
| `k8s/bitmagnet.nix:23` | `TMDB_API_KEY` | TEMPLATE | `{{ secrets.tmdb_api_key }}` |
| `k8s/dawarich.nix:94` | `OIDC_CLIENT_SECRET` | TEMPLATE | `{{ secrets.dawarich_oidc_client_secret }}` |
| `k8s/dawarich.nix:95` | `POSTGRES_PASSWORD` | TEMPLATE | `{{ secrets.dawarich_postgres_password }}` |
| `k8s/dawarich.nix:96` | `SECRET_KEY_BASE` | TEMPLATE | `{{ secrets.dawarich_secret_key_base }}` |
| `k8s/immich.nix:78` | `DB_PASSWORD` | TEMPLATE | `{{ secrets.immich_postgres_password }}` |
| `k8s/lldap.nix:12` | `LLDAP_JWT_SECRET` | TEMPLATE | `{{ secrets.lldap_jwt_secret }}` |
| `k8s/lldap.nix:13` | `LLDAP_KEY_SEED` | TEMPLATE | `{{ secrets.lldap_key_seed }}` |
| `k8s/longhorn.nix:42` | `CIFS_USERNAME` | NON-TEMPLATE | `len=61` |
| `k8s/longhorn.nix:43` | `CIFS_PASSWORD` | TEMPLATE | `{{ secrets.hetzner_storage_box_543132_sub1_password }}` |
| `k8s/newt.nix:6` | `NEWT_SECRET` | TEMPLATE | `{{ secrets.newt }}` |
| `k8s/obsidian-livesync.nix:5` | `adminUsername` | TEMPLATE | `{{ secrets.obsidian_livesync_couchdb_admin_username }}` |
| `k8s/obsidian-livesync.nix:6` | `cookieAuthSecret` | TEMPLATE | `{{ secrets.obsidian_livesync_couchdb_cookie_auth_secret }}` |
| `k8s/obsidian-livesync.nix:7` | `adminPassword` | TEMPLATE | `{{ secrets.obsidian_livesync_couchdb_admin_password }}` |
| `k8s/obsidian-livesync.nix:8` | `erlangCookie` | TEMPLATE | `{{ secrets.obsidian_livesync_couchdb_erlang_cookie }}` |
| `k8s/paperless.nix:52` | `secret` | TEMPLATE | `{{ secrets.paperless_pocketid_client_secret }}` |
| `k8s/paperless.nix:55` | `token_auth_method` | NON-TEMPLATE | `len=18` |
| `k8s/paperless.nix:93` | `PAPERLESS_SECRET_KEY` | TEMPLATE | `{{ secrets.paperless_secret_key }}` |
| `k8s/paperless.nix:94` | `POSTGRES_PASSWORD` | TEMPLATE | `{{ secrets.paperless_postgres_password }}` |
| `k8s/pingvin-share-x.nix:107` | `secretName` | NON-TEMPLATE | `len=13` |
| `k8s/pocketid.nix:11` | `MAXMIND_LICENSE_KEY` | TEMPLATE | `{{ secrets.maxmind_license_key }}` |
| `k8s/pocketid.nix:12` | `ENCRYPTION_KEY` | TEMPLATE | `{{ secrets.pocketid_encryption_key }}` |
| `k8s/qui.nix:9` | `QUI_OIDC_CLIENT_SECRET` | TEMPLATE | `{{ secrets.qui_oidc_client_secret }}` |
| `k8s/recyclarr.nix:10` | `radarr_api_key` | TEMPLATE | `{{ secrets.radarr_api_key }}` |
| `k8s/recyclarr.nix:11` | `sonarr_api_key` | TEMPLATE | `{{ secrets.sonarr_api_key }}` |
| `k8s/recyclarr.nix:183` | `secretName` | NON-TEMPLATE | `len=13` |
| `k8s/spoolman.nix:62` | `POSTGRES_PASSWORD` | TEMPLATE | `{{ secrets.spoolman_postgres_password }}` |
| `k8s/trek.nix:14` | `ENCRYPTION_KEY` | TEMPLATE | `{{ secrets.trek_encryption_key }}` |
| `k8s/trek.nix:15` | `OIDC_CLIENT_SECRET` | TEMPLATE | `{{ secrets.trek_oidc_client_secret }}` |
| `k8s/trek.nix:55` | `existingSecret` | NON-TEMPLATE | `len=11` |

Non-template matches explained:
- `k8s/paperless.nix:55` `token_auth_method` — an OIDC auth-method name, not a secret.
- `k8s/pingvin-share-x.nix:107`, `k8s/recyclarr.nix:183` `secretName`,
  `k8s/trek.nix:55` `existingSecret` — Kubernetes object names, not secret values.
- `k8s/longhorn.nix:42` `CIFS_USERNAME` — a literal username (61 chars), not a
  password. Flagged at the plan gate; approved for migration to a template key
  in pass 4 (scope flag b).

## NC-10 listed items

Every file:line item listed in the NC-10 finding title was checked individually:
all are TEMPLATE assignments whose referenced keys exist in `k8s/secrets.yaml`.
The finding's reported "value lengths" match the template-string lengths exactly
(e.g. `k8s/newt.nix:6` reported length 18 = `{{ secrets.newt }}` at 18 chars),
showing the audit pattern-scan measured placeholder strings, not secret values.

## Conclusion

NC-10 is a **false positive**: no literal secret values exist in `k8s/*.nix`.
All k8s secret material flows through kluctl templates into the sops-encrypted
`k8s/secrets.yaml`, which is itself SOPS-encrypted in repo history (NC-08).
Recommend closing NC-10 as not-a-finding. Consequence for the runbook: the
NC-10 values were never exposed via the repo and need no repo-exposure rotation
(re-confirmed against a fresh history scan at RB-2 execution time).
