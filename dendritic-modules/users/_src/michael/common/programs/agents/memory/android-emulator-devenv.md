# Android emulator on devenv/nix (verified 2026-12, turgor KMP project)

- devenv's android module already ships the emulator binary, avdmanager and
  sdkmanager, and sets ANDROID_USER_HOME / ANDROID_AVD_HOME to
  `<project>/.android` — but nixpkgs androidenv carries **no system images**
  (its repo.json has no system-images group; the SDK's system-images dir
  stays empty). Install images with
  `sdkmanager --sdk_root=<writable dir> "system-images;android-35;google_apis;x86_64"`
  into a gitignored project dir (the nix SDK itself is read-only).
- Google names API 37 system images `android-37.0` (minor-version naming,
  like platforms 37.0/37.1/37.2), not `android-37` — grep listings
  accordingly.
- The module's enterShell prepends **build-tools/lib64** and the **NDK
  toolchain lib dir** to LD_LIBRARY_PATH. Their bundled libc++ shadows the
  emulator's own and the emulator crashes at startup
  (`undefined symbol _ZNSt3__113__hash_memoryEPKvm in libabseil_dll.so`).
  The vulkan-loader and libglvnd entries are safe. Verified by isolation
  (each entry tested individually with `emulator -accel-check`): fix by
  filtering `build-tools|ndk` entries out of LD_LIBRARY_PATH when launching
  the emulator. With a clean env, `emulator -accel-check` reports KVM usable.
- AVD creation: `avdmanager create avd -n <name> -k <image> -b x86_64
  -p <dir>` has **no flags for resolution/density/RAM** — patch the
  generated config.ini afterwards (sed) or hand-write config.ini plus the
  `<name>.ini` pointer file in ANDROID_AVD_HOME. No Pixel/Samsung device
  definitions ship in cmdline-tools, so exact matching needs custom
  hardware values either way.
- Match physical devices by measuring them, never from spec sheets:
  `adb shell wm size`, `adb shell wm density` (Galaxy S21 5G = 1080x2400 @
  **480** dpi, not the 421-ppi panel bucket; Pixel 10a = 1080x2424 @ **420**
  dpi, not 440). Also `adb shell settings get secure navigation_mode`
  (0 = 3-button nav) and `cat /proc/meminfo` for RAM.
- devenv scripts: `scripts.<name>.exec` accepts a **file path**
  (`exec = ./scripts/foo.sh;`) — plain bash, no nix `''${` escaping, and
  the eval cache tracks the files (edits propagate on next `devenv shell`;
  verified with a live edit test).
