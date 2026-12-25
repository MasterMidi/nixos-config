---
name: security-audit
disable-model-invocation: true
description: >-
  Run a comprehensive, read-only security audit of this machine, a fleet of
  reachable hosts (tailnet + internal LAN), a NixOS config repo, or a k8s
  cluster. Orchestrates clean-context subagents (compromise-check, hygiene,
  network, nixos-config, k8s — the last two conditional), each writing its own
  report, then merges them into one audit at docs/security/<YYYY-MM-DD>/
  (audit.md + findings.json + reports/). Manually invoked only: run
  /security-audit or ask the agent to run an audit when you want one.
metadata:
  display-name: Security Audit
---

# Security Audit

> **Manually invoked only** — this skill never auto-loads
> (`disable-model-invocation: true`). Run `/security-audit` or ask the agent to
> run an audit when you want one.

Produces a comprehensive, fix-ready security audit. **This skill audits only —
it never applies fixes, never commits, and never modifies any target.** A later
fix pass (human-approved diffs) consumes `findings.json`.

## Output layout (default)

`<CWD>/docs/security/<YYYY-MM-DD>/` (date from `date +%F`; the user may override
the path):

```
docs/security/<YYYY-MM-DD>/
├── audit.md            ← merged comprehensive audit (main agent writes this)
├── findings.json       ← machine-readable register of every finding (fix-agent input)
├── scope.md            ← targets, authorization, rules given to every subagent
├── raw.tar.gz.sops     ← sops-encrypted archive of reports/raw/ (committed; safe on public remotes)
└── reports/
    ├── <area>.md       ← one report per subagent area
    └── raw/            ← plaintext raw tool output — GITIGNORED, local only
```

Artifact policy: plaintext `reports/raw/` is gitignored
(`docs/security/*/reports/raw/`) and must be `jj file untrack`ed if already
tracked; the sops-encrypted `raw.tar.gz.sops` is committed instead. Pack +
encrypt with `scripts/archive-raw.sh <audit-dir>`; restore plaintext locally
with `scripts/decrypt-raw.sh <audit-dir>`. Reports (`*.md`), `audit.md`,
`findings.json` and `scope.md` stay tracked — the repo already reveals
infrastructure topology, only raw command output is treated as sensitive. If
the repo lacks the ignore rule or the sops creation rule, add them (show the
diff, wait for human approval) or ask the user where artifacts go — never push
plaintext raw output to a remote.

## Hard safety rules (apply to you and every subagent)

1. **Read-only everywhere.** Tools run ephemerally (`nix shell nixpkgs#<pkg>` on
   NixOS hosts); nothing installed, no config changes, no reboots, no service
   restarts. Remote hosts: write only to `/tmp` and clean up; prefer capturing
   stdout locally. Use root (`sudo -n`) only where a tool requires it.
2. **Never write secret values, tokens, private keys or passwords into any
   report or raw file.** Redact; reference by name/path/fingerprint only. Never
   `cat /etc/shadow` (`passwd -S` status-only is fine). kubectl is read-only
   (`get`/`describe`/`auth can-i`/`config view`); secrets names/types only,
   never `-o yaml`/`-o json` on secrets.
3. **Active scanning only within the depth the user authorized at the Phase 0
   gate.** No exploit scripts, no brute force, no denial-of-service. TCP only
   unless UDP was explicitly authorized. Use safe timing (`-T4`,
   `--host-timeout`).
4. **Artifact-first:** large outputs go to files under `reports/raw/<area>/`;
   summarize in context. Write each report **incrementally from the start** so
   partial progress survives interruption.
5. Record `not run: <tool> — <reason>` for anything that fails; never silently
   skip. Known gap: `chkrootkit`/`rkhunter` are removed from nixpkgs
   (unmaintained upstream) — record the gap as a finding, do not attempt them.
6. Long commands (>4 min): run as a background process (`tools.process.start`)
   polled with `tools.process.output`; **stop every process you started** before
   finishing.
7. Cross-check runtime state against declared config when a config repo is in
   scope (on NixOS, undeclared running state is a compromise signal).
8. No commits (jj), no `nixos-rebuild switch`, no repo file modifications
   outside the audit output dir (plus the artifact-policy files in Phase 3,
   which require human approval).
9. Findings format: ID `<area>-NN`, severity (critical/high/medium/low/info),
   scope, title, evidence (command + short excerpt + raw file path),
   recommendation (concrete; NixOS option names marked "verify option name
   before applying"), status `open`.

## Phase 0 — Intake & scope (main agent)

1. Discover targets: `tailscale status` (if present), SSH config / known hosts,
   and — if a NixOS fleet repo is in CWD — `inventory/data/hosts.nix`. Probe
   reachability (`ssh -o BatchMode=yes -o ConnectTimeout=5 <host> hostname`).
   Record offline/unreachable targets as "not scanned".
2. Determine conditional areas: `nixos-config` runs only if any target is NixOS
   or a NixOS config repo is in scope; `k8s` runs only if a cluster is reachable
   (`kubectl config get-contexts`).
3. Write `scope.md` from `assets/scope-template.md` into the output dir:
   targets, addresses, authorization, rules, output paths.
4. **Gate (single question, sole tool call):** present the target list and ask
   which scan depth is authorized — e.g. "host checks only" / "host checks +
   light active scans (top ports, discovery sweep)" / "full port scans
   (all 65535 TCP)". Wait for the answer; never scan beyond it. If the user
   already stated a depth, skip the gate.

## Phase 1 — Dispatch subagents (main agent)

Spawn one clean-context subagent per applicable area, in parallel
(`Promise.allSettled` over `tools.agents.spawn`), then `wait` for results.
Children do **not** inherit your context: put the rules in `instructions` and
the mission in `message`; tell each child to read `<output-dir>/scope.md` first
and its persona file `agents/<area>.md` (absolute path) before starting.

| Area | Persona | Runs when | ID prefix |
|---|---|---|---|
| compromise-check | `agents/compromise-check.md` | always, per reachable host | CC |
| hygiene | `agents/hygiene.md` | always, per reachable host | HY |
| network | `agents/network.md` | always, within authorized scan depth | NET |
| nixos-config | `agents/nixos-config.md` | any NixOS target or NixOS config repo in scope | NC |
| k8s | `agents/k8s.md` | a k8s cluster is reachable | K8 |

Each child writes `reports/<area>.md` + `reports/raw/<area>/` incrementally and
returns one short paragraph (paths, finding counts by severity, not-run list) —
no large dumps in chat.

If a child's turn dies with a transient model error (ReadError / name
resolution), retry with `tools.agents.send_message` telling it to continue from
the files that already exist — this recovered four failed turns in the first
real run of this skill. If your harness has no subagent tool, run the areas
sequentially in-context instead and state in `audit.md` that subagent isolation
was unavailable.

## Phase 2 — Merge (main agent)

1. Read all area reports. Build `findings.json` per `assets/findings-schema.md`.
2. Write `audit.md` per `assets/audit-template.md`: executive summary, scope &
   method, limitations, critical findings in full detail, tables of the rest,
   cross-cutting themes (findings appearing in several areas are
   cross-referenced, not duplicated), a phased remediation plan referencing
   finding IDs, and the fix-pass contract below.
3. Verify: finding counts in `audit.md` match `findings.json`; every finding
   has a source pointer.

## Phase 3 — Artifacts (main agent; human-approved diffs)

1. `scripts/archive-raw.sh <output-dir>` — packs `reports/raw/`, encrypts to
   `<output-dir>/raw.tar.gz.sops`, and verifies the round-trip entry count.
   Requires a `.sops.yaml` creation rule matching
   `docs/security/.*\.tar\.gz\.sops$` (add an admin-only key group if missing;
   show the diff and wait for approval).
2. Ensure `docs/security/*/reports/raw/` is in `.gitignore` and run
   `jj file untrack <output-dir>/reports/raw/` (gitignore does **not** untrack
   already-tracked files in jj). Show diffs; wait for approval before committing.
3. jj refuses to snapshot files over `snapshot.max-new-file-size` (default
   1 MiB) — large archives need the repo-local limit raised
   (`jj config set --repo snapshot.max-new-file-size 4194304`); flag this to the
   user when you do it.
4. Restore plaintext locally anytime with `scripts/decrypt-raw.sh <output-dir>`.

## Phase 4 — Review gate (main agent)

Present the output paths + a short summary (finding counts by severity, top
actions). **Single-question gate** (`ask_user_question`, one question, sole tool
call in the step): approve / request changes. Wait for the human. **This skill
ends here** — fixes are a separate, human-approved pass.

## Fix-pass contract (for the later agent consuming findings.json)

- Work only on `status: "open"` findings, severity-ordered or by remediation
  phase. Read `source_report` at `source_line` for full evidence first.
- Verify every NixOS option name with the NixOS MCP server (channel `unstable`)
  before proposing it; recommendations marked "verify option name before
  applying" are deliberately unverified.
- Produce diffs per repo rules (jj; dry-build before applying; show the diff and
  wait for human approval before commit/switch). Rollback via
  `nixos-rebuild switch --rollback`.
- Secret rotation is partly manual (rotate at the provider, then update sops) —
  list each secret, its location, and the rotation target; ask the human to
  perform provider-side rotation.
- After applying, re-run the relevant area and set `status: "closed"` (date +
  note) or `"accepted"` (reason) in `findings.json`. Never delete findings.

## Harness notes (Mistral Vibe)

- Invocation: `disable-model-invocation: true` (frontmatter) — the model never
  auto-loads this skill; the user invokes it explicitly (`/security-audit`).
  `user-invocable` stays default-true so it remains in the slash menu.
- Subagents: `tools.agents.spawn({name, message, instructions})` — direct
  dispatch; spawn returns immediately, results arrive as notifications after the
  top-level `wait`. Follow-ups via `tools.agents.send_message({agent_path,
  message})`. Child names are permanent per session.
- Gates: exactly one question via `ask_user_question`, `multiSelect: false`;
  the gate must be the **sole tool call** in its response step (finish file
  reads/writes in an earlier step first); emit visible chat text before the gate.
- Artifact-first: never dump reports in chat — write files and link paths.
- If no subagent tool is available, say so in `audit.md` and run the areas
  sequentially in-context.
