# AGP 9 + KMP Android toolchain (verified 2026-12)

- Since AGP 9.0 the KMP plugin (`org.jetbrains.kotlin.multiplatform`) cannot be
  combined with `com.android.application`/`com.android.library` in the same
  module. Structure: a `shared` module with
  `com.android.kotlin.multiplatform.library` (Android target configured inside
  `kotlin { android { ... } }` — no top-level android extension) plus a separate
  app module with only `com.android.application` (AGP built-in Kotlin; no
  kotlin-android plugin).
- Built-in Kotlin picks its KGP version automatically from Kotlin plugins
  declared in the root `plugins {}` block (e.g. kotlin-multiplatform 2.5.0 with
  `apply false`) — no opt-out flags needed.
- The compose compiler plugin (`org.jetbrains.kotlin.plugin.compose`, version =
  Kotlin version) works in app modules on built-in Kotlin.
- Compose Multiplatform 1.13 AAR metadata hard-requires compileSdk >= 37.1
  (build fails at checkDebugAarMetadata otherwise). Minor-SDK DSLs: KMP library
  module uses `kotlin { android { compileSdk { version = release(37) {
  minorApiLevel = 1 } } } }`; app module (CommonExtension) uses
  `compileSdk = 37` + `compileSdkMinor = 1` (verified via javap on
  gradle-api). nixpkgs androidenv carries minor platforms (37.0/37.1/37.2) —
  check repo.json in the pinned nixpkgs source tree in /nix/store.
- CMP 1.13 deprecates the `compose.runtime`/`compose.foundation`/
  `compose.material3` shorthand aliases; declare coordinates directly:
  `org.jetbrains.compose.runtime:runtime:<cmpVersion>` etc. (coordinate
  version = CMP version).
- Do not fight the android-block `compilerOptions` DSL across AGP/KGP versions
  (it changed; Groovy docs show `compilerOptions.options.jvmTarget`, Kotlin
  top-level block receiver lacks jvmTarget): omitting jvmTarget config entirely
  works — KGP/AGP defaults align (JDK 17).
- AGP 9.5 defaults: Gradle 9.6.0, build-tools 36.0.0, JDK 17, max API 37.
  Match the nix/devenv SDK buildTools.version to AGP's default or the build
  fails looking for the wrong build-tools.
- AGP 9.5 KMP-library host tests: `kotlin { android { withHostTest { } } }`
  creates the `androidHostTest` compilation and includes `commonTest`.
  Manually adding an `androidUnitTest` source set/dependsOn edge does not
  create a test compilation; verify with `:shared:testAndroidHostTest`.
