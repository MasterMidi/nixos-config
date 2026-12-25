# Vibe session resume failures — pending-question poisoning + store recovery

(2026-12-25, Mistral Vibe CLI 3.2.2, Unified Harness)

## Symptom

`vibe --resume <id>` is rejected on every attempt; `~/.vibe/logs/vibe.log` shows:

```
WARNING Rejected session/resume: invalid request parameters:
callback.detail.user_input.request.questions.N.header:
String should have at most 20 characters
```

The CLI then silently falls back to a brand-new empty session, which looks
like "resume fails".

## Root cause

The session's last turn ended on an `ask_user_question` tool call in which one
question `header` exceeded the 20-character schema limit. The call was rejected
at call time (`InvalidToolCall: ... header ... is longer than 20 characters`,
`retryable: false`), but the failed call is persisted as a **pending
transition** in the session store. Every resume re-validates that stored
callback and rejects the entire resume request. A single over-long header
permanently poisons the session.

## Prevention

- `ask_user_question` headers: **max 20 chars** — count them before calling.
  Keep them short by construction (e.g. "aether admin svc", not
  "aether admin services").
- A rejected/interrupted turn can still leave pending state behind, so short
  headers are the only real defense.

## Recovery procedure (proven)

Session store: `~/.vibe/logs/session/unified/<session-id>/`.

- Conversation history: `journal/*.jsonl` — `projection_delta` records; collect
  `append_entry` / `replace_entry` ops, entries have `type`
  message / reasoning / effect (messages carry `role` + `content`).
- Pending tool calls with full argument payloads:
  `generations/<seq>/runtime-state.json` →
  `pending_transition.observations[*].candidate.message.content[*].arguments.value`
  (also `.../arguments.raw` for the raw JSON string).
- Agent scratchpad notes: `<session-dir>/scratchpad/`.
- Procedure that worked: extract transcript + scratchpad notes + pending
  question set into the new session's scratchpad, re-ask the pending questions
  with valid headers, continue the work there. Nothing material is lost.

## Optional repair of the original session (untested end-to-end)

Shorten the offending header string in
`generations/<seq>/runtime-state.json` (back up the whole session directory
first), then retry `vibe --resume <id>` once no live process holds the lock in
`~/.vibe/logs/session/active/`. Caveats: journal records are sha256-chained
(`record_sha256` / `previous_record_sha256`, manifest hash in `CURRENT`) and
`chunks/` files are content-addressed (filename = sha256), so editing those
risks integrity-check failures — patch `runtime-state.json` only, and expect to
fall back to recovery-by-copy if validation still fails.
