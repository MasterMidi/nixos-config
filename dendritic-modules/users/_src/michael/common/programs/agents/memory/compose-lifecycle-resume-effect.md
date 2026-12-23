# Compose lifecycle resume effects (verified 2026-12)

- `androidx.lifecycle.compose.LifecycleResumeEffect` requires at least one key and a `LifecycleResumePauseEffectScope` block ending in `onPauseOrDispose { ... }`; it is not a simple `onResume` callback.
- For a composition-local date/state refresh, use a stable key such as `Unit`, update the state in the resume block, and provide an empty `onPauseOrDispose` clause when no cleanup is needed.
