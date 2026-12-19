# Benchmark results

## Baseline: Qwen3-1.7B Q4_K_M, 4 threads

Config: llama.cpp commit 76559a2, CPU backend, `-c 2048 -t 4 -n 64`, one fixed
prompt (19 tokens), 5 consecutive runs via `scripts/repeat-baseline.sh`.
Raw data: `benchmarks/baseline-q4km-t4.csv`.

| Metric | Mean | Median | Min | Max |
|---|---|---|---|---|
| Prompt processing (t/s) | 22.83 | 22.73 | 22.56 | 23.21 |
| Generation (t/s) | 6.10 | 6.40 | 4.47 | 6.81 |
| Total time (ms) | 11413 | 10661 | 10090 | 14935 |

Observations:
- Prompt processing is stable across runs (about 3% spread).
- Generation varies much more. Run 3 (4.47 t/s, 14.9 s total) is an outlier.
  Cause not established. Excluding run 3, mean generation is 6.51 t/s.
- The 19-token prompt is short, so prompt t/s here is a rough figure only.
- All 64 generated tokens were spent in Qwen3's thinking phase.
