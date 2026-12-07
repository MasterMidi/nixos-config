# Zenith Qwen4 (llama.cpp) tuning — RX 7800 XT, 16 GB VRAM, 30 Gi RAM

Serving Qwen4-35B-A3B (unsloth UD-Q4_K_M, two-file split: 23.7 GB model +
11.5 GB n-gram table) via `services.llama-cpp-router` on
`http://zenith:8080/v1`, model id `qwen4`.

Current profile (step 1 of the ladder): **thinking mode on, 524288 (512K)
context, n-cpu-moe 32, K q8_0 / V q4_0, draft-mtp 3**.

## Version gate

Qwen4 (`qwen4exp`) needs llama.cpp >= v1.1.1 (b12977; arch support + `-ot`
landed in b12969). The nixos-unstable promotion of 2026-12-06 brought
llama-cpp 1.1.1 into the pin, so the temporary package override was dropped.
Verify what will actually be served:

```bash
nix eval /etc/nixos#nixosConfigurations.zenith.config.services.llama-cpp-router.package.version
# must print 1.1.1 or newer
```

## Measured memory budget (2026-12-09, 262k profile)

- Router's own fit numbers: model needs **12458 MiB at n_ctx=262144**
  (N=30) against **16034 MiB free** — the ~1.9 GiB gap is the desktop
  session on the same card.
- Card usage settled at ~14.1/16 GiB; RAM: 13 GiB available with the
  model resident (table 11.5 GB + ~16.8 GB experts).
- Consequences of the measurements:
  - Every extra n-cpu-moe step moves ~0.52 GB between RAM and VRAM.
  - 512K context costs ~+3.2-4 GiB VRAM over 262k (KV doubles, compute
    buffer grows ~0.6 GiB) — that is why step 1 raises n-cpu-moe to 32.
  - RAM is the hard wall: keep ~8 GiB available during fills; below
    that the desktop starts swapping/OOMing.

## Monitoring

```bash
watch -n1 rocm-smi                                   # VRAM used / SCLK load
radeontop                                            # GPU util live
watch -n2 'free -g; echo; rocm-smi --showmeminfo vram --json'
journalctl -u llama-cpp-router -f                    # load + fit numbers
curl -s http://zenith:8080/health
```

## Benchmarks

Decode is the metric that matters now (thinking runs are long). Watch
both the answer and the reasoning, plus timings:

```bash
bench() {
  curl -s http://zenith:8080/v1/chat/completions -H 'Content-Type: application/json' -d '{
    "model": "qwen4",
    "messages": [{"role": "user", "content": "Write a Python function that merges two sorted lists."}],
    "max_tokens": 1024, "temperature": 1.0, "top_p": 0.95
  }' | jq '{tok_s: .timings.predicted_per_second,
            prefill: .timings.prompt_per_second,
            thought: (.choices[0].message.reasoning_content // "" | length),
            content: (.choices[0].message.content // "" | length)}'
}
bench; bench   # run twice; the second is the warm number
```

Notes:
- First requests after a load are slow while the n-gram table pages into
  RAM; always re-run warm.
- Thinking output appears in `reasoning_content` (its length is in the
  bench output); the answer is in `content`.
- Per-request sampling overrides the preset; use the same values in the
  curl as in the config for comparable runs.

## Step ladder — one knob per step, measure, keep or revert

Apply each step in `hosts/zenith/services/default.nix`, then:

```bash
nixfmt hosts/zenith/services/default.nix && jj describe -m "tune step N" && dply .#zenith
```

and confirm the load with `journalctl -u llama-cpp-router -n 30` — the
log line `model name=qwen4 needs on ROCm0: ... at n_ctx=...` is the
router's own fit verdict; a failed fit prints an error instead.

### Step 1 — 512K + thinking on (applied)

contextSize 262144 → 524288, reasoning off → on, nCpuMoe 30 → 32,
sampling switched to Qwen's thinking-mode set (temp 1.0, top-p 0.95,
top-k 20, presence-penalty 0).
Expected: fit line ~15.1 GiB at n_ctx=524288 (< 16.0 free); ~1 GiB VRAM
margin; RAM available drops to ~12 GiB.
If the load FAILS (VRAM): raise nCpuMoe by 1 and redeploy, repeat until
it fits. If it fits with >2.5 GiB spare: try nCpuMoe 31 for faster decode
(each GPU layer ≈ +2-3 tok/s decode).

### Step 2 — MTP depth with thinking (decode)

Thinking emits many tokens, so MTP acceptance pays off most here.
Try specDraftNMax: 3 (current) → 2 → 0, bench each warm:
depth 0 isolates the MTP win; the updated (2026-12-07) MTP heads accept
~0.85/0.68/0.54 at depth 1/2/3, so expect depth 3 ≳ depth 2 ≫ depth 0.
Keep the fastest. (Depth 4 not offered: the 4090 tests found the shipped
default 4 slower than off.)

### Step 3 — KV quality at 512K (V cache)

cacheTypeV q4_0 → q8_0 costs ~+1.3 GiB VRAM (funded by nCpuMoe +2 → 34,
which costs ~1 GiB RAM — check RAM headroom first, ~12 GiB available
now). Reason: long-context needle tests on V q4_0 showed recall loss at
big windows; q8_0 held 33/33. If you run agentic/long-context workloads,
this is the quality step; if the model is for short chats, skip it and
keep the speed.

### Step 4 — Prefill (if you push big contexts)

ubatchSize 512 → 1024 lifts long-prompt prefill if VRAM allows
(compute buffer grows; check the fit line after the change). ub 256 is
the fallback if step 3 made VRAM too tight. Measure with a ~50k-token
paste (`prompt_per_second` in the bench output).

### Step 5 — Context trade-offs (the last resort knobs)

If RAM got too tight in step 3 (available < 8 GiB), pick one:
- contextSize 524288 → 393216 (384K) — drops KV ~25%, keeps V q8_0
- or revert step 3 (V back to q4_0) and keep 512K
Do not go below 262144 without re-reading the Qwen4 context/needle data.

## What NOT to change

- `-fa on` (flash-attn) — required for quantized KV cache.
- `ot = per_layer_token_embd=CPU` — the 11.5 GB n-gram table must stay in
  system RAM; on the card it is instant OOM.
- `load-mode none` — avoids mmap page-cache double counting (measured).
- `parallel = 1` — the full window goes to the single request; parallel 2
  halves the context per slot and evicts the prefix cache between slots.

## Acceptance

- [x] version gate: llama.cpp >= 1.1.1 (system_fingerprint b12977-1579b02)
- [x] both splits in /home cache, / not grown
- [x] `curl http://zenith:8080/v1/models` lists `qwen4`
- [x] step 1 loads at 512K (n_ctx_slot = 524288, fit line 13009 MiB,
      VRAM settled 15.4/16 GiB with the desktop; needed n-cpu-moe 36 —
      the MTP drafter's own f16 cache + compute buffers (~2.3 GiB at
      512K) are not in the router's fit estimate: N=32 died at the MTP
      kv cache, N=34 at the MTP compute buffers)
- [x] warm decode ~55 tok/s with thinking on, MTP depth 3 (first
      measurement, n-cpu-moe 36; the ladder's step 2 sweeps the MTP
      depth to confirm 3 is the fastest)
- [ ] RAM available >= 8 GiB during a long fill (measure during a long
      thinking run: ~11 GiB available expected at N=36)
- [ ] desktop stays usable during a long thinking run
