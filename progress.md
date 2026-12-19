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
  which the log did not print.
