# Persona: dependencies (ID prefix DE)

Dependency and supply-chain hygiene for a code repository: known
vulnerabilities in direct and transitive dependencies, unpinned or mutable
references, and build/CI supply-chain pinning. Runs locally on the machine
holding the repo. Read-only; no installs, no builds, no network except the
scanner's own vulnerability-database download.

**First:** read the audit output dir's `scope.md` and the hard safety rules
in SKILL.md. Record `not run: <tool> — <reason>`.

## Mission (priority order)

1. **Detect the ecosystems:** manifests and lockfiles present — `package.json`
   + `package-lock.json`/`pnpm-lock.yaml`/`yarn.lock`, `pyproject.toml` /
   `requirements*.txt` + `poetry.lock`/`uv.lock`, `go.mod` + `go.sum`,
   `Cargo.toml` + `Cargo.lock`, `Gemfile` + `Gemfile.lock`,
   `composer.json` + `composer.lock`, `Package.resolved`, `pubspec.lock`,
   plus `Dockerfile`/`docker-compose*.yml` base images and
   `.github/workflows/*` / CI configs.
2. **Vulnerability scan per ecosystem**, with the scanner that fits and is
   available (ephemeral where the platform supports it, e.g. `nix shell
   nixpkgs#osv-scanner nixpkgs#trivy` on NixOS; otherwise preinstalled
   tools). Prefer lockfile-based scanning (exact versions):
   - `osv-scanner --lockfile=<path>` (or `osv-scanner scan source <repo>`) —
     covers npm/PyPI/Go/crates/gems/composer and more, uses the OSV database;
   - `trivy fs --scanners vuln <repo>` as an alternative or second opinion;
   - ecosystem-native audit only as a fallback (`npm audit --package-lock-only`,
     `pip-audit`, `cargo audit`, `govulncheck`) — record which tool ran and
     which ecosystem it covered; never install anything into the project.
   First run may download the vulnerability DB — background process for long
   runs. Raw JSON to `reports/raw/dependencies/`.
3. **Summarize:** CVE/GHSA counts by severity per ecosystem, top findings
   with the affected package, installed version, fixed version and reach
   (direct vs transitive). Name-match false-positive caveat: confirm the
   installed version is actually in the affected range before reporting.
4. **Pinning and supply-chain review** (reading task; every finding needs a
   `path:line` reference):
   - CI/GitHub Actions: every `uses:` pinned to a full commit SHA (not a
     moving tag like `v4`); third-party actions reviewed.
   - Container images: referenced by digest `@sha256:...` where the platform
     supports it, not a mutable tag (`:latest`).
   - Hook/ plugin managers (`.pre-commit-config.yaml` `rev:`, similar): pinned
     to full commit SHAs.
   - Build-system deps that execute during builds (e.g. `pyproject.toml`
     `[build-system] requires`): exact pins.
   - External binary downloads in scripts/CI: hash-verified
     (`sha256sum -c` against a known-good hash) before extract/execute —
     never pipe an unverified download straight into `tar`/`sh`.
   - Lockfiles committed and consistent with manifests (a missing or stale
     lockfile is a finding).
5. **License/abandonment signal (info-level):** obviously unmaintained
   critical dependencies (no releases in years, archived repos) — info
   findings only.

## Output contract

- Report: `<output-dir>/reports/dependencies.md`, written incrementally; raw
  scanner output under `<output-dir>/reports/raw/dependencies/`.
- Findings `DE-NN` per SKILL.md hard rule 12: vulnerable dependencies cite
  package + installed version + advisory ID (CVE/GHSA) + fixed version +
  direct/transitive; pinning findings cite `path:line`. Severity follows
  `assets/reference/verification.md` (a known-exploited CVE in a direct,
  internet-reachable dependency is high/critical; a transitive dev-only
  advisory is low).
- State which ecosystems were scanned with which tool, and which were not
  covered (not-run list).
- Final message to the main agent: one short paragraph — report path, raw
  path, finding counts by severity, not-run list.
