# Progress

## Milestone 1: Reproducible baseline (2026-12-19)

- [x] `177d6ff` docs: environment, build, model and capture setup (`docs/setup.md`)
- [x] `49e2a93` feat: repeatable run script with captured timings (`scripts/run-baseline.sh`)
- [x] `d329832` perf: 5-run baseline at 4 threads (`docs/benchmark-results.md`, CSV)

Baseline (Qwen3-1.7B Q4_K_M, 4 threads, ctx 2048): prompt about 22.8 t/s,
generation about 6.1 t/s mean (median 6.4).

### Open issues
- Generation run 3 was a slow outlier (4.47 t/s). Cause not established.
- The setup commands were recorded from what we executed, but a from-scratch
  rebuild has not been tested. Planned for the final milestone.
- Peak RAM and CPU utilization are not measured yet.
- Qwen3 spends the 64-token budget on its thinking phase, so outputs end mid-thought.
- The KV cache size (224 MiB) matches the formula only if head dim is 128,
  which the log did not print. Resolved in M2: head dim is 128.

## Milestone 2: Inference fundamentals (2026-12-20)

- [x] `0a4d22c` docs: tokenization section and glossary start (`docs/inference-fundamentals.md`)
- [x] `c647d8b` perf: prefill vs decode throughput (`benchmarks/prefill-decode-t4.md`)
- [x] `f0efb4a` docs: KV cache size verified against model metadata

Findings (llama-bench, 4 threads): prefill 33.7 t/s at 19 tokens and 44.3 t/s at 128 tokens, decode 9.9 t/s. The chat template adds 8 tokens to our 11-token prompt (19 total). KV cache formula gives 224 MiB, matching the log.

### Open issues
- `llama-cli` (prompt 22.8, generation 6.1 t/s) and `llama-bench` (33.7 and 9.9 t/s) disagree. Cause not established.
- Decode being memory-bandwidth bound is an estimate (about 11.8 GiB/s implied), not directly verified.
- The KV cache element type (f16) is inferred from the size match, not printed in the log.
- TTFT is defined in the glossary but not yet measured end to end.
- Peak RAM and CPU utilization are still unmeasured.
- Generation outlier from M1 (run 3) is still unexplained.
