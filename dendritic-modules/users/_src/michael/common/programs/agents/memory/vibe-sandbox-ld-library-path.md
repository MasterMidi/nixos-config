# Vibe tool session LD_LIBRARY_PATH breaks pipewire-linked binaries

The Vibe agent's bash/tool session exports
`LD_LIBRARY_PATH=/nix/store/...-pipewire-<ver>-jack/lib` (for its own audio
stack). Any binary linking pipewire/JACK then fails with symbol lookup
errors — e.g. scrcpy: `libjack.so.0: undefined symbol:
pw_thread_loop_set_thread_utils` — **in the agent's session only**, not in
the user's normal terminal.

Diagnose: run the binary with `env -i` (clean environment). If it works
there, the session env is the cause, not the project or the nix package.
Work around inside agent commands by stripping that entry from
LD_LIBRARY_PATH; do not "fix" the user's project for an agent-sandbox
artifact.
