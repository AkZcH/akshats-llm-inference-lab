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

## Benchmark suite (Milestone 3)

Runner: `scripts/bench.sh <label> [threads]`. Config: `llama-bench`, Qwen3-1.7B Q4_K_M, 4 threads, 3 repetitions per test, 5 s delay between tests, llama.cpp 76559a2. Raw JSON and resource reports: `benchmarks/results/`.

| Test | Run 1 (t/s) | Run 2 (t/s) |
|---|---|---|
| pp19 (prefill) | 33.07 ± 5.87 | 32.00 ± 3.23 |
| pp128 (prefill) | 49.33 ± 1.43 | 49.38 ± 0.80 |
| pp512 (prefill) | 50.15 ± 0.95 | 49.57 ± 0.88 |
| tg32 (decode) | 11.02 ± 0.80 | 10.76 ± 0.81 |
| tg128 (decode) | 10.27 ± 0.32 | 9.35 ± 0.54 |

Run 2 resources (`/usr/bin/time -v`, whole process including load and pauses): peak RSS 2,107,248 KB (2.01 GiB), average CPU 319% of 400%, elapsed 2:11.82. Run 1 did not record resources.

Observations:
- Prefill plateaus near 50 t/s from 128 tokens up. The 19-token row is noisy (up to 18% deviation).
- Decode is steady at about 9.4 to 11 t/s. Tg128 differs between runs by about 9%. Cause not established.
- Peak RAM of about 2 GiB leaves about 1 GiB of headroom inside the 3.0 GiB available to WSL.
- Average CPU includes model loading and the pauses, so it understates busy time during tests.

### llama-cli vs llama-bench discrepancy

| Tool | Prompt (t/s) | Generation (t/s) | Setup |
|---|---|---|---|
| llama-cli (5-run baseline) | 22.8 | 6.1 | 19-token prompt, 64 generated, ctx 2048, 4 threads |
| llama-bench | 29.05 ± 1.88 | 9.89 ± 0.59 | pp19, tg64, 5 reps, no delay, 4 threads |

- Not explained by test shape or pauses (same shape, no delay, still about 10 t/s decode).
- Not explained by `-v` logging (early llama-cli runs without `-v` gave 6.0 and 6.9 t/s generation).
- Untested candidates: context setup differences, sampling and terminal streaming work in llama-cli.
- Status: open. Numbers from the two tools are not comparable.
