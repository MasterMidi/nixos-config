# RB-3a verification — terranix workdir relocation (2027-01-01)

Pass A of security-patch run 2 (scope: RB-3 + cleanup residuals).
Finding: NC-05 (relocation part; Storage Box rotation RB-2d declined by user
2026-12-26 = accepted risk).

## Change

- `infra/default.nix`: terranix `workdir` for cloudflare-dns, hcloud-aether,
  hcloud-storage-box changed from `infra/.terranix/<name>` to
  `~/.local/state/terranix/<name>` (tilde form per user edit at the pass gate;
  terranix interpolates workdir unquoted into the bash wrapper, tilde
  expansion verified working).
- `infra/README.md`: 5 path references updated; lock-file paragraph corrected
  (lock file now lives outside the repo, nothing to commit).
- `docs/plans/01-remote-opentofu-state.md`: goal path reference updated.
- On-disk move (user-approved apply step): the three workdirs moved from
  `infra/.terranix/` to `~/.local/state/terranix/`; `infra/.terranix` removed.

## Verification (all 2027-01-01, from meridian)

1. `jj st` snapshot; `nixos-rebuild dry-build --flake .#meridian` rc=0
   (only pre-existing evaluation warnings).
2. Wrapper inspection: generated `plan`/`init` wrappers contain
   `mkdir -p ~/.local/state/terranix/cloudflare-dns` etc.; bash tilde
   expansion tested OK.
3. `nix run .#cloudflare-dns.plan` rc=0 — state read from the NEW location
   and diffed against live Cloudflare. Plan: 4 to add, 2 to change
   (mgrlab_apex_aaaa, mgrlab_mail_aaaa, mgrlab_wildcard_aaaa,
   mgrlab_www_aaaa created; mgrlab_mail_spf + mgrlab_protonmail_spf updated
   to include `ip6:2a01:4f8:c17:3c6f::/64`).
4. `nix run .#hcloud-aether.plan` rc=0 — Plan: 1 to add
   (`hcloud_rdns.aether_ipv6_host`, dns_ptr mail.mgrlab.dk).
5. `nix run .#hcloud-storage-box.plan` rc=0 — **No changes**, infrastructure
   matches configuration.

## Pre-existing issues found during verification (NOT caused by the move)

1. **Provider-lock drift in all three workdirs** (the exact failure mode
   infra/README.md documents): cloudflare lock pinned 5.27.0 vs nixpkgs
   constraint 5.30.0; hcloud lock pinned 1.70.2 vs newer constraint. Would
   have failed identically from the old location. Remedy applied with user
   approval: `nix run .#<cfg>.init -- -upgrade` for all three configurations
   (relocks .terraform.lock.hcl in the state dirs). Note: the README's
   "via the dev shell" instruction is stale — the working command is the
   `.init` wrapper passthru.
2. **Unapplied IPv6 config drift** (user's own work, matches NET-07 IPv4/IPv6
   alignment): the 4 AAAA + 2 SPF cloudflare changes and the hcloud
   aether_ipv6_host rdns record are in repo config but were never applied
   (last applies: cloudflare 2026-11-04, hcloud-aether 2026-09-10). Applying
   them is the user's call, not part of this pass.
3. **Nested junk dir**: `~/.local/state/terranix/cloudflare-dns/infra/` —
   recursive artifact from a past mis-invocation (relative workdir created
   inside itself; contains only a `.terraform/plugin_path` file, no state).
   Moved along with the workdir; deletion recommended (user gate).

## Rollback

Move the three dirs back to `infra/.terranix/` + `jj abandon` the pass
change. Lock-file relocks are routine and redoable.
