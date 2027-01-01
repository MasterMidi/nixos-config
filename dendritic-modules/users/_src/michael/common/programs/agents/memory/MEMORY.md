# Memory Index

Format: one line per note — `- [topic](file.md) — what it holds`.
Notes live next to this file, one Markdown file per topic.
Never store secrets, tokens, keys or private IPs here.

Notes:

- [GitHub issue change descriptions](github-issue-change-descriptions.md) — prefix change subjects with the GitHub issue number.
- [.NET 8 Source Link in Git worktrees](dotnet8-relative-worktrees.md) — work around the unsupported `relativeworktrees` extension for local builds.
- [build123d profile wire validity](build123d-profile-wire-validity.md) — self-intersecting profile wires yield invalid faces (garbage tessellation in viewers, silently deformed revolves); validate faces and prefer constrained arcs over free Beziers.
- [AGP 9 + KMP Android toolchain](agp9-kmp-android-toolchain.md) — AGP 9 two-module KMP structure (com.android.kotlin.multiplatform.library + app on built-in Kotlin), KGP version alignment, CMP 1.13 compileSdk 37.1 requirement + minor-SDK DSLs, direct compose coordinates.
- [Gradle wrapper bootstrap on NixOS/devenv](nix-android-gradle-wrapper.md) — nixpkgs gradle too old for AGP 9; generate wrapper in a temp dir with minimal settings.gradle.kts; devenv script pattern; .android/ keystore gitignore + jj untrack.
- [adb phone not visible](adb-device-not-visible.md) — inspect USB interfaces (ADB = class ff/42/01), replug after enabling USB debugging, check device-node ACLs before udev rules.
- [Vibe session LD_LIBRARY_PATH vs pipewire](vibe-sandbox-ld-library-path.md) — agent tool session exports a pipewire-jack LD_LIBRARY_PATH that breaks pipewire-linked binaries (scrcpy); test with `env -i` before blaming the project.
- [Android emulator on devenv/nix](android-emulator-devenv.md) — no system images in nixpkgs androidenv (use sdkmanager --sdk_root); API 37 images named android-37.0; enterShell LD_LIBRARY_PATH (build-tools/NDK libc++) crashes the emulator; avdmanager can't resolve images outside the nix SDK root; measure device density via adb, never spec sheets.
- [adb screencap black frames + device state](android-screenshot-and-device-metrics.md) — locked phone (FLAG_SECURE keyguard) or off panel captures pure black; `cmd statusbar collapse` closes the shade safely; screen-timeout experiments mislead on One UI.
- [EGM skills on Mistral Vibe](egm-on-vibe-harness.md) — persona/resource paths at plugin root (not skill folder), direct-dispatch Goldfish via agents.spawn, single-question gate + artifact-first conventions for egm-brainstorm/egm-draft; egm-resolve interactive-breakdown gates, batch-accept directives, child-delegated edit application, escaped-quote artifacts, cross-item adaptation tracking, two-batch diff-approved resolve application with per-decision gates (2026-12-25).
- [Compose material3 snackbar & swipe facts](compose-material3-snackbar-swipe-facts.md) — SnackbarHost queues sequentially (dismiss-current for replace semantics), CMP 1.13 SwipeToDismissBox has no parked-open state, println reaches logcat, Short/Long durations.
- [Compose lifecycle resume effects](compose-lifecycle-resume-effect.md) — LifecycleResumeEffect keys and required onPauseOrDispose cleanup clause.
- [ideas.txt parking-lot convention](ideas-txt-parking-lot.md) — park out-of-scope ideas as plain-text lines in the project-root ideas.txt instead of expanding task scope; author handles them later.
- [Vibe session resume recovery](vibe-session-resume-recovery.md) — a stored ask_user_question with a >20-char header poisons all resumes ("Rejected session/resume ... header: String should have at most 20 characters"); recover by extracting history from journal/*.jsonl + generations/*/runtime-state.json pending_transition into a new session; keep question headers ≤20 chars (2026-12-25).
- [jj workspace & sops archive gotchas](jj-workspace-sops-gotchas.md) — moving @ reverts the working-copy .gitignore (re-snapshots ignored files; move untracked out first), `jj file untrack` for tracked files, snapshot.max-new-file-size for large archives, sops binary creation_rules + --filename-override + round-trip verify (2026-12-25).
- [sops creation_rules matching](sops-creation-rules-matching.md) — path_regex rules are unanchored, first-match-wins; a `secrets/.*` rule governs any path containing `secrets/`; compute the actual matching rule before assuming key coverage (2026-12-25).
- [Scanner false positives in templated code](scanner-false-positives-templated-code.md) — length-based scan evidence measures source strings (Nix ${}, kluctl {{ }}), not rendered secrets; classify template-vs-literal and check file liveness before remediating; verify values are not shared with live services before scoping rotation (2026-12-25).
- [jj local ignore & history purge](jj-local-ignore-history-purge.md) — jj honors .git/info/exclude (verified 0.48) but ignore does not untrack tracked files; jj-native recipe to purge a file from all history (untrack in working copy first, then jj edit + untrack at the introducing change), verified via old-vs-new commit diff (2026-12-26).
- [App map for visual UI projects](app-map-visual-ui-projects.md) — always create/maintain an app-map.md (every screen, button, section → exact repo-relative file + symbol) for projects with a visual UI; reference it from the project AGENTS.md context map.
- [Global agent skills via home-manager](global-agent-skills-home-manager.md) — how "install a skill globally for all agents" works on this fleet: HM agents.skills into read-only ~/.agents/skills, nixos-repo _packages convention, jj st + dry-build + switch workflow
- [jj + Codeberg push auth](jj-codeberg-push-auth.md) — fj OAuth token invisible to git HTTPS pushes (use SSH remote URL with jj); fj repo create flags; fjo/berg archived vs forgejo-cli; ancestors() counts the virtual root (2026-12-28).
- [devenv-direnv-zed](devenv-direnv-zed.md) — devenv .envrc direnv wiring (eval "$(devenv direnvrc)" + use devenv) and Zed's built-in load_direnv integration
- [Kubernetes: ConfigMap/Secret changes need a pod restart](k8s-configmap-secret-pod-restart.md) — subPath mounts and secretKeyRef/configMapKeyRef env do not update on deploy; rollout restart (or checksum pod annotation) required
