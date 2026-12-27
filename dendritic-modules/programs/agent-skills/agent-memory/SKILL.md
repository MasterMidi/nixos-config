---
name: agent-memory
description: Load this skill when you need to record, update, or remove a note in the user's cross-project agent memory (MEMORY.md index plus one file per topic, deployed at ~/.config/agents/memory) — typically after work ships and you have a durable cross-project lesson, or when the user asks to update memory. Delegates the write workflow to a subagent so memory writes never dirty pending work in the default checkout and never clutter the calling context.
---

# Agent Memory

**Delegate the write to a subagent. Do not perform the workflow yourself, and
do not read the references file into your own context.**

## When to use (routing)

- Cross-project lesson (would still matter in a different project) → delegate
  per below.
- Project-only lesson → do NOT use memory; write it in that project's
  AGENTS.md or a dated note in its `docs/decisions/` instead.
- Reading memory (e.g. checking MEMORY.md before non-trivial work) is always
  safe via `~/.config/agents/memory` — only WRITES go through the subagent.

## Hard rules for the handoff

1. Never write through `~/.config/agents/memory` yourself — it is a
   home-manager symlink into the default checkout's working tree and would
   dirty pending work.
2. Never include secrets, tokens, keys, or private IPs in the note text or
   index line you hand over.
3. jj only, never raw git; the nixos-config repo rules apply (show a diff and
   wait for approval before committing/integrating when required).

## Delegation contract

Spawn a subagent (agents tool) with a prompt containing exactly:

1. **The memory to save**: the topic (kebab-case slug), the full note text
   (Markdown), and the MEMORY.md index line
   (`- [Topic](file.md) — what it holds`).
2. **The how-to path**: the absolute path to this skill's workflow reference —
   `<skill-base-dir>/references/memory-workflow.md`. The skill's base directory
   is shown when the skill loads; append `/references/memory-workflow.md`.
3. **The instruction**: read that references file first (it is the authoritative
   how-to), then execute the workflow end-to-end and report back: the memory
   commit id (described `docs(memory): <topic>`), the default checkout's final
   `jj st`, and any conflicts encountered and how they were resolved.

Memory commits are always described `docs(memory): <topic>` (subject only).
