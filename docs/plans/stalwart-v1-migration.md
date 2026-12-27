# Stalwart v1 Migration On Aether

## Status

**Migration completed on 2026-12-06** — aether now runs the
enterprise-compiled Stalwart v1 on `/var/lib/stalwart`; mail clients
reconnected without re-downloading and the functional checks passed. This
document remains as the record of the migration and the runbook for the
kept rollback artifacts (see Phase 4). It was written against the pinned
nixpkgs (rev `e713fda`, 2026-11-29) and re-verified 2026-12-06.

## Goal

Replace the running Stalwart 0.16 deployment with Stalwart v1 with a single
short maintenance window, preserving all accounts, mail, calendars, contacts,
identities, spam training data, the outbound queue, and scheduled tasks. The
0.16 data store is never modified and remains the rollback fallback until the
v1 deployment has proved itself. The v1 service uses the plain `stalwart`
user/group and `/var/lib/stalwart`, so the v0.16 data stays isolated in its
own `stalwart-16` folder and the migration cannot touch it by accident.

## Decisions

- Migrate with upstream `stalwart-migrate` in a single-window final run. The
  store is only ~313 MB, so incremental runs are unnecessary.
- Use **nixpkgs packages** — no custom `pkgs/` derivation. The tool is the
  top-level `pkgs.stalwart-migrate-enterprise` (nixpkgs ships both tool
  variants); the server is `pkgs.stalwart_1.override { stalwartEnterprise =
  true; }`, because nixpkgs has no v1 enterprise attribute (`stalwart-
  enterprise` is the 0.15 one). See
  [Tool/server version pairing](#tool-and-server-version-pairing).
- New layout: user/group `stalwart` with **fixed uid/gid 209** (never used in
  nixpkgs' id maps, below the dynamic allocation range), state under
  `/var/lib/stalwart`, RocksDB database at `/var/lib/stalwart/db`. The old
  `stalwart-16` user and `/var/lib/stalwart-16` stay untouched until
  Phase 4. The fixed id lets `stalwart-migrate run --owner 209:209` pre-own
  the migrated store before the `stalwart` user even exists on the host.
- Replace the existing `stalwart.service` unit contents in place, keeping the
  unit name so ACME `reloadServices` and muscle memory stay unchanged.
- Keep the declarative settings pattern: recovery-mode preStart applies an
  NDJSON plan with `stalwart-cli apply` on every start. All environment
  variables the pattern depends on still exist in v1
  (`STALWART_RECOVERY_MODE`, `STALWART_RECOVERY_MODE_PORT`,
  `STALWART_RECOVERY_ADMIN`, `STALWART_PUBLIC_URL`, `STALWART_HOSTNAME` —
  verified in the v1.2.0 source).
- Keep ACME-managed TLS via NixOS `security.acme`; Stalwart continues to load
  the certificate files from `/var/lib/acme/mail.mgrlab.dk`.
- `stalwart_1` is used **without an overlay**, so it substitutes from
  cache.nixos.org; aether never builds it (see
  [The 0.16.27 build failure](#the-01627-build-failure-oom)).

## Current State (verified 2026-12-04)

- `hosts/aether/mailserver.nix` runs `pkgs.stalwart_0_16` with a manual
  `stalwart.service` because the nixpkgs `services.stalwart` module still
  targets v0.15 (TOML settings). This remains true for v1; the custom
  service stays.
- **The running server is believed to be 0.16.23** while the flake evaluates
  `stalwart_0_16` to 0.16.27 — verify on the host before the window.
  `stalwart-migrate` requires the source to be exactly 0.16.27, so the
  current config must be deployed before the migration (Phase 0).
- Pinned nixpkgs provides `stalwart_1` 1.2.0 (OSS build, no `enterprise`
  feature) with `passthru.webui` (webui **2.1.1**) and
  `passthru.spam-filter` (spam-filter **3.0.4**), `stalwart-cli` 2.0.1, and
  `stalwart-migrate` 1.0.8 (OSS build).
- Data store: RocksDB with blobs inside the database (no external blob store),
  ~313 MB total under `/var/lib/stalwart-16`. Root filesystem has ~20 GB free.
- Settings are managed as an NDJSON plan applied by
  `stalwart-cli apply` against a temporary recovery-mode listener on
  `127.0.0.1:18080` during `preStart` (port stays closed in the firewall).
- The WebUI is reached through Pangolin's Traefik over the `podman1` bridge on
  port 4848; the firewall only exposes 4848 on that interface. Mail protocols
  (25, 465, 587, 993) terminate directly at Stalwart.
- The admin password comes from the `STALWART_ADMIN_PASSWORD` SOPS secret via
  `LoadCredential` and is used through the recovery-admin mechanism.

## The 0.16.27 Build Failure (OOM)

Deploying the current config (Phase 0) failed with
`rustc was terminated by a deadly signal` while compiling stalwart's own
`registry` crate: rustc exceeds available RAM and is killed (earlyoom / kernel
OOM), which cargo-auditable reports as a deadly signal. Root cause is
stalwart's Cargo release profile (`codegen-units = 1` + fat LTO, unchanged in
v1), which makes the heaviest crates and the final link need several GB of
rustc RSS — more than meridian or aether can spare.

Resolution: the `stalwart_0_16` overlay (aws-lc-sys build fix + memory
profile overrides) was removed again — the stock pinned package
substitutes from the binary caches, so no host compiles 0.16 at all. The
enterprise-compiled v1 server (phase 2) does deviate from stock and
therefore compiles once per pin; `mailserver.nix` gives it
`CARGO_PROFILE_RELEASE_LTO = "thin"` and
`CARGO_PROFILE_RELEASE_CODEGEN_UNITS = 16` so modest-RAM hosts survive
the build, and the post-build hook serves the result via ncps. If a
build still OOMs somewhere, build on the host with the most RAM
(zenith).

## Tool And Server Version Pairing

Two constraints that are easy to get wrong:

1. **Edition match.** The migration tool must be the same build as the
   server: a store written by the `-oss` tool build is refused by an
   enterprise-compiled server and vice versa, and the `answers.toml`
   written by `prepare` is bound to the tool build that produced it.
   This deployment uses the **enterprise builds of both**: the tool is
   `pkgs.stalwart-migrate-enterprise` (installed on aether by phase 1;
   nixpkgs ships the enterprise variant alongside the OSS one), the
   server is `pkgs.stalwart_1.override { stalwartEnterprise = true; }`
   (phase 2). Without a license key the enterprise-compiled server runs
   Community features only — upstream ships the same binary for both
   editions — but its store format matches the tool's, and a later
   Enterprise subscription is only a license key in the `Enterprise`
   settings object: no rebuild, no data migration. `prepare` was re-run
   with the enterprise tool on 2026-12-06 (report reviewed: 2897 objects,
   12 dropped — only the obsolete `LLM_*` spam tags — 0 errors), so
   `run --final` must use the same build; the phase-1 deployment puts
   it on aether's PATH as `stalwart-migrate`.
2. **Store format match.** Tool v1.0.8 "writes stores for Stalwart
   v1.0.3 and later" (its README), and the store format is unchanged
   through v1.2.x (SCHEMA_CHANGES §1.9). The server is 1.2.0, so the
   pairing holds. Before the window, re-verify
   `nix eval .#nixosConfigurations.aether.pkgs.stalwart_1.version` and
   `...pkgs.stalwart-migrate-enterprise.version` and re-read the tool's
   changelog if either moved.

## What Changes Between 0.16 And v1 (for this deployment)

Settings are JMAP/registry objects in both versions, but v1 renumbers every
id space and renames several fields. Raw copies are unsafe; everything goes
through name-based conversion (the migration tool for the store, the
converted plan for the declarative settings).

The v1 plan embedded in `mailserver.nix` was produced with the official
converter (`stalwart-migrate` v1.0.8, `cli-plan/convert_plan.py convert`)
from a copy of the deployed v0.16 plan, with the recommended answers, and
reviewed against its report. The resulting renames:

| 0.16 plan entry | v1 replacement |
|---|---|
| `NetworkListener.tlsImplicit` | `implicitTls` (`useTls` unchanged) |
| `Http.useXForwarded = true` | `Http.clientIpSource = "xForwardedFor"` plus `Http.forwardedHops = 1` (Traefik is a single proxy hop). Keep the 4848 listener reachable only via the `podman1` interface: with `clientIpSource != "peer"` any client that bypasses the proxy could spoof its address. The existing firewall rule already enforces this. |
| `MtaConnectionStrategy.sourceIps."0".sourceIp` | `localIps."0".localIp` |
| `Application.enabled` | `enable` |
| `Application.resourceUrl` | same field, but webui 2.1.1 from `${pkgs.stalwart_1.webui}/webui.zip`; v1 serves only WebUI v2 |
| `SpamSettings.spamFilterRulesUrl` | field name unchanged; spam-filter 3.0.4 from `${pkgs.stalwart_1.spam-filter}` |
| Domain, Certificate, SystemSettings, Tracer Journal, `unpackDirectory`, `urlPrefix` | unchanged |

The converter flags the Tracer upsert's `matchOn: ["@type"]` as "unknown
property" — a limitation of its offline validator; `stalwart-cli` itself
accepts arbitrary `matchOn` properties and stored tracer objects do carry
`@type`, so the op is kept as converted.

Behaviour changes visible to users after the switch:

- OAuth tokens issued by 0.16 are not migrated: everyone signs in to the
  WebUI again.
- IMAP UIDs, UIDVALIDITY, account/document/thread ids and change history are
  preserved. Thunderbird does **not** re-download mailboxes.
- CalDAV/CardDAV/WebDAV clients fetch their data once more (entity tags
  change); sync tokens stay valid. The Thunderbird calendar/address book
  modules on meridian/zenith are affected once, then settle.
- The full-text search index is rebuilt after v1 starts; search results are
  incomplete until it finishes.
- v1's `--config` flow and the recovery-mode environment variables are
  unchanged from 0.16, so the preStart pattern ports over as-is.

## Phase 0 — Pre-Flight (no downtime)

1. Deploy the current config to `aether` (`dply .#aether`) — **done**: the
   deployed phase 1 ships `pkgs.stalwart-migrate-enterprise` in the host
   packages and substitutes the stock 0.16.27 package instead of building
   it. Verify the running server is **0.16.27**
   (`stalwart --version`), check `journalctl -u stalwart` for a clean
   preStart `apply`, and confirm mail flows (send/receive test).
2. Cold backup: stop the service, copy the store, start it again.

   ```bash
   ssh aether
   sudo systemctl stop stalwart
   sudo cp -a /var/lib/stalwart-16 /var/lib/stalwart-16-backup
   sudo systemctl start stalwart
   ```

3. Re-verify the version pairing from
   [Tool and server version pairing](#tool-and-server-version-pairing)
   against the current pins, and confirm the disk still has room for a
   second ~313 MB copy.

## Phase 1 — Migration Window

Estimated downtime: minutes (one copy of ~313 MB plus finalisation).

3. **Prepare** (interactive, needs a real TTY, runs as root on aether since
   the store is `0700` owned by `stalwart-16`):

   ⚠️ **Already done on 2026-12-06** with the enterprise build
   (`pkgs.stalwart-migrate-enterprise`, on aether's PATH as
   `stalwart-migrate`): report reviewed, 0 errors, every question
   answered. Only re-run `prepare` if `run` reports an unanswered
   question — and always with the same enterprise build; the OSS tool
   refuses this state directory's answers file.

   ```bash
   sudo stalwart-migrate prepare \
     --source /var/lib/stalwart-16/config.json \
     --state /var/lib/stalwart-migrate
   ```

   Expected questions and answers for this deployment:
   - Data categories: keep all defaults (queue, tasks and spam model are
     copied by the final run only).
   - External blob store reuse: moot — blobs live inside the RocksDB store
     and are always copied.
   - Client address behind a reverse proxy (asked because `useXForwarded`
     is set): header `xForwardedFor`, one trusted proxy hop.
   - Changed defaults: follow the per-setting recommendation.

   Then review `/var/lib/stalwart-migrate/prepare-report.txt` for dropped
   objects and warnings. The tool opens the v0.16 store **read-only**; the
   source is never written.

4. **Create the empty target store directory and config** (uid/gid 209 is
   the fixed `stalwart` user the v1 service will run as):

   The target store **must be empty** when the final run starts. If
   `/var/lib/stalwart` still holds the old v0.15 test database (never
   migrated or reused, see README), move it aside first — the migration
   must not run against it, and any leftovers make the tool refuse:

   ```bash
   # If it exists at all:
   sudo mv /var/lib/stalwart /var/lib/stalwart-v015-test-backup
   ```

   Then create the target:

   ```bash
   sudo install -d -o 209 -g 209 -m 0700 /var/lib/stalwart
   cat <<'EOF' | sudo tee /var/lib/stalwart/config.json >/dev/null
   { "@type": "RocksDb", "path": "/var/lib/stalwart/db" }
   EOF
   sudo chown 209:209 /var/lib/stalwart/config.json
   ```

   The tool fingerprints source and target configs and refuses a later run
   with different definitions, so this file must keep the same content
   through the final run. The v1 service's preStart writes the
   Nix-generated config to the same path with identical content.

5. **Stop 0.16 and run the single final copy:**

   ```bash
   sudo systemctl stop stalwart
   sudo stalwart-migrate run --final \
     --source /var/lib/stalwart-16/config.json \
     --target /var/lib/stalwart/config.json \
     --state /var/lib/stalwart-migrate \
     --owner 209:209
   ```

   The command asks to confirm 0.16 is stopped and watches the source store
   for 30 seconds before copying. It then copies everything including the
   final-run categories, recalculates quotas, queues every object for search
   indexing, verifies a sample of accounts, and writes `final-report.txt`.

6. **Review the report** before starting v1:

   ```bash
   sudo stalwart-migrate report --state /var/lib/stalwart-migrate --severity error
   ```

   Error rows block finalisation; `--allow-errors` only if the remaining
   errors are understood and acceptable. With time to spare, run
   `stalwart-migrate verify --full` for a full comparison.

## Phase 2 — Deploy The v1 Config

7. Deploy the second commit of this change set (`dply .#aether`). The new
   preStart boots the recovery listener on 18080, re-applies the converted
   plan idempotently over the migrated settings, and the main process
   starts v1 on `/var/lib/stalwart`. Watch the journal for the version
   banner, plan apply, and listener binds. Nothing compiles on aether:
   `stalwart_1` and `stalwart-cli` substitute from the binary caches.

## Phase 3 — Verification And Rollback Safety

8. Functional checks, in order:
   - `stalwart --version` reports 1.2.x; unit is `active`.
   - Listeners bound on 25/465/587/993 (e.g. `ss -tlnp | grep stalwart`).
   - Thunderbird IMAP reconnects without re-downloading (UIDs preserved).
   - SMTP send + inbound receive test message; check SPF/DKIM/DMARC still
     pass on the receiving side.
   - Admin UI at `https://mail.mgrlab.dk/admin` through Pangolin: sign in
     again (OAuth tokens were dropped), using the same
     `STALWART_ADMIN_PASSWORD` SOPS secret via recovery-admin.
   - Spam filter rules loaded (the converted `DISPOSABLE_REPLY_TO` and new
     `AI_*` tags appear in the report; stock tags are added by the final
     run).
   - Outbound queue drained normally (handed over by the final run).
   - Journal tracer still logging at info.
   - Expect searches to return incomplete results until the index rebuild
     finishes; CalDAV/CardDAV clients refetch once.
9. **Do not delete anything yet.** Keep:
   - `/var/lib/stalwart-16` (untouched source, pristine fallback),
   - `/var/lib/stalwart-16-backup` (cold copy),
   - `/var/lib/stalwart-migrate` (state directory; `rollback` needs it —
     it is part of the restic backup set).
10. Rollback paths:
    - **Before v1 has served users:** no tool needed — the 0.16 store was
      never modified. Deploy the previous generation and start the old
      service on `/var/lib/stalwart-16`.
    - **After v1 has served users:** `stalwart-migrate rollback` copies the
      v1 store into a *new, empty* 0.16 store, restoring original settings
      via `--forward-state /var/lib/stalwart-migrate`:

      ```bash
      sudo systemctl stop stalwart
      sudo stalwart-migrate rollback \
        --source /var/lib/stalwart/config.json \
        --target /var/lib/stalwart-rollback/config.json \
        --state /var/lib/stalwart-rollback \
        --forward-state /var/lib/stalwart-migrate \
        --owner "$(id -u stalwart-16):$(id -g stalwart-16)"
      ```

      Then point the 0.16 service at the rollback store (deploy the
      previous generation and adjust its `dataDir`). Mail received while
      v1 ran comes along; mail clients see no UID resets here either.

## Phase 4 — Cleanup (executed 2026-12-06)

11. Remove the 0.16 artifacts: `stalwart-16` user/group,
    `/var/lib/stalwart-16`, `/var/lib/stalwart-16-backup`, the
    `/var/lib/stalwart-16` backup path in `hosts/aether/backup.nix`, and
    `pkgs.stalwart-migrate` from `environment.systemPackages` if it is no
    longer wanted on the host (keep it available somewhere while the state
    directory exists, for rollback).

    Status: the backup paths are removed from `hosts/aether/backup.nix` in
    the cleanup change; deleting the on-disk stores and the stale
    `stalwart-16` user/group is manual (aether is deployed via deploy-rs,
    and NixOS does not remove users or delete state directories):

    ```bash
    # Preconditions: tonight's restic run backed up the v1 store, the FTS
    # rebuild finished, and the stalwart-16 snapshots exist in restic
    # history (they were in the backup set until now).
    sudo rm -rf /var/lib/stalwart-16 /var/lib/stalwart-16-backup
    sudo rm -rf /var/lib/stalwart-v015-test-backup   # if it was moved aside
    sudo rm -rf /var/cache/stalwart                   # v0.15 webadmin cache
    sudo userdel stalwart-16 && sudo groupdel stalwart-16
    ```

12. Update documentation:
    - The "Aether mail server" section in `README.md` (paths, versions,
      plan schema, WebUI v2). — done in the cleanup change.
    - Self-review `AGENTS.md` for new conventions worth recording — notably
      the tool/server version-pairing rule (OSS build of the tool for the
      OSS build of the server; tool release must match the server's store
      format). Reviewed 2026-12-06: the rule is host-specific and stays in
      this plan and the `mailserver.nix` comments; nothing general enough
      for `AGENTS.md`.
13. Optionally drop `/var/lib/stalwart-migrate` and
    `/var/lib/stalwart-rollback` once 0.16 is fully retired.

    Kept for now, together with `pkgs.stalwart-migrate-enterprise` in
    `environment.systemPackages`: the state directory is what `rollback`
    and `report`/`verify` need, and it is part of the restic backup set.
    After deleting it, a rollback to v0.16 is only possible by restoring
    the v0.16 store from restic history first. Also keep the pre-migration
    NixOS generation on aether until then (`nix-env --list-generations`
    before any `nix-collect-garbage`).

## Risks And Watch Items

- **0.16.27 prerequisite.** The window fails before it starts if the running
  server is still 0.16.23; `prepare` refuses other releases. Phase 0 step 1
  is mandatory.
- **`--owner` correctness.** A store left owned by root makes the v1 service
  fail to open it. Both the manual directory creation and the final run must
  set uid/gid 209 ownership.
- **Mass-removal guard.** If the tool reports held removals ("the source
  lists fewer accounts than the state database"), stop and investigate —
  that symptom means the source config points at the wrong store. Never
  paper over it with `--allow-mass-removal` without understanding why.
- **Recovery port exposure.** Recovery mode binds all interfaces on
  18080; it must stay closed in the firewall (it already is).
- **Version drift.** Upstream releases quickly; re-read the
  `stalwart-migrate` changelog for anything newer than v1.0.8 that affects
  this plan before executing, and re-check that the pinned nixpkgs still
  pairs tool and server (store-format section above).

## References

- Migration overview: https://stalw.art/docs/migration/upgrade-0-16/
- Tool README (requirements, options, rollback):
  https://github.com/stalwartlabs/stalwart-migrate
- Schema differences v0.16.27 → v1.2.3:
  https://github.com/stalwartlabs/stalwart-migrate/blob/main/SCHEMA_CHANGES.md
- Reverse proxy and `clientIpSource`: https://stalw.art/docs/server/reverse-proxy/
