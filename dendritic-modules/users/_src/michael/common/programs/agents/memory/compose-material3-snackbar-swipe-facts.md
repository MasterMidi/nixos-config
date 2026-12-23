# Compose material3: snackbar and swipe facts (verified 2026-12-23)

Verified during an EGM design session on a CMP 1.13 / Kotlin 2.5.0 project (Turgor). Re-verify against your exact CMP version before relying on these.

- **SnackbarHost shows one snackbar at a time, and concurrent `showSnackbar` calls queue sequentially** — they do NOT replace each other by default. "New action replaces the previous confirmation" semantics require explicitly dismissing the current snackbar (`currentSnackbarData?.dismiss()`) before showing the next. (Earlier assumptions that the default "replaces" were wrong; the queue behavior is the default.)
- **Visual stacking of snackbars is not built in** — it requires a custom host composable (column of surfaces, per-item timeouts).
- **`SnackbarDuration.Short` ≈ 4s, `Long` ≈ 10s.** With a latest-only undo slot, duration only governs the solo-action undo window; a new action dismisses the previous confirmation regardless.
- **CMP 1.13 material3 `SwipeToDismissBox` supports settled/dismissed states only — no "parked open" sticky-reveal state.** A sticky left-reveal (row stays open showing an action button) needs hand-rolled `anchoredDraggable`/offset code or a third-party KMP library; expect it to dominate a small feature's work and bug surface.
- **`println` reaches logcat on Android** — zero-dependency debug logging in `commonMain` without expect/actual; readable via a logcat-filter script.
- **`kotlin.time.Clock`/`Instant` are stable since Kotlin 2.3** (stdlib option, no opt-in on 2.5.0); kotlinx-datetime remains the choice when calendar-day/timezone semantics matter.
- **Material3 1.5.0 can re-confirm the same swipe anchor during re-sort/recomposition.** Returning `false` from deprecated `confirmValueChange` vetoes the transition but does not guarantee one callback per physical swipe; guard the first directional commit until `Settled`, and verify on device.
