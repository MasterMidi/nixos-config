# App map for visual UI projects

For any project with a visual UI (web app, mobile app, desktop app), create and
maintain an `app-map.md` as part of initial setup — do not wait to be asked.
Put it at the project root unless the project's AGENTS.md defines another docs
layout, and reference it from the project AGENTS.md context map so every agent
session reads it before searching code.

## What it contains

- Every screen/route, and every button, section, dialog, and reusable component
  on it
- For each element: the exact repo-relative file path plus the symbol
  (composable/function/class) where it is defined — symbol names, not line
  numbers (line numbers rot)
- Non-UI logic files and tests, briefly
- A "keeping this map updated" rule: update the map in the same change that
  adds, moves, renames, or deletes a UI element

## Why

Cuts search time to find the correct element, ensures the right one is found,
and gives agent and human a shared mental model of the layout.

Example: Turgor (Kotlin Multiplatform / Compose) keeps `app-map.md` at the
repo root with per-screen tables mapping each bar, button, and row to the
symbols in `App.kt`.
