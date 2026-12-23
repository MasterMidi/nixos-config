# Gradle wrapper bootstrap on NixOS / devenv (AGP 9 era)

- nixpkgs' `gradle` (8.14.x) cannot configure projects using AGP 9.x
  (NoClassDefFoundError, e.g. ProjectTypeBinding) — AGP 9.5 needs Gradle 9.6+.
- Workaround: generate the wrapper in a temp dir, then copy `gradlew`,
  `gradlew.bat` and `gradle/wrapper/*` into the project. The temp dir must
  contain a minimal `settings.gradle.kts` — in a completely empty dir Gradle
  runs in "no-build mode" where the `wrapper` task does not exist.
- Wrapper files are project-independent; the jar produced by Gradle 8.x
  bootstraps Gradle 9.6.0 fine via `gradle wrapper --gradle-version 9.6.0`.
- devenv pattern: expose the bootstrap as a script runnable in the shell:
  `scripts.<name>.exec = '' ... ''` in devenv.nix.
- devenv's android module auto-generates `local.properties` (sdk.dir pointing
  into the nix store, regenerated on shell entry when the SDK hash changes) and
  redirects the Android user home into the project — an `.android/` dir with
  the debug keystore appears in the project root. Gitignore `.android/`; if
  files were already tracked, `jj file untrack` them explicitly (jj keeps
  tracked files tracked despite new ignore rules).
