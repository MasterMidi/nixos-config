# Secret-scanner false positives in templated code

Lessons from a fleet security audit + patch run (2026-12-25, nixos-config repo).

- **Length-based evidence is unreliable in templated configs.** Pattern scanners that report "value lengths" measure the SOURCE string, not the rendered secret: a Nix interpolation `"${inventory...username}"` (61 chars) or a kluctl template `{{ secrets.newt }}` (18 chars) looks exactly like a plaintext literal of that length. Always classify template-vs-literal before remediating; hash-compare against known sops values when reuse is possible.
- **Check liveness before fixing.** A finding in an unimported/never-evaluated file (dead code after a migration) is repo hygiene, not a live exposure: verify the file is actually imported and the service actually runs (e.g. `podman ps`, import graph) before wiring secrets into it. Dead-code findings are often better fixed by neutering literals in place or deleting the file than by sops-migration (which is unverifiable for never-evaluated files and deploys unused secret material).
- **Verify no value is shared with a live service** (hash-compare against live sops values, grep for the identifier repo-wide) before scoping rotation — dead-service values die with the service; shared ones need coordinated rotation.
- When neutering literals, use a value-agnostic script (match key names + assert match counts, replace quoted values) so secret values never transit chat, diffs, scripts, or process listings.
