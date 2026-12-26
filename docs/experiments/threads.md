# Experiment: thread count

**Question:** how do prefill and decode speed depend on the thread count (`-t`)?

**Variable:** `-t` in 1, 2, 4, 6, 8, 12. Fixed: Qwen3-1.7B Q4_K_M, `llama-bench` pp128 and tg64, 3 repetitions, 3 s delay between tests, llama.cpp 76559a2. Script: `scripts/sweep-threads.sh`. Raw data: `benchmarks/results/20261226-072200-threads.json` (run A, ascending thread order) and `20261226-091647-threads.json` (run B, descending).

**Hypotheses (before running):** prefill is compute-bound and keeps improving up to 8 to 12 threads. Decode is memory-bound and plateaus around 4 to 6. 12 threads may hurt, because the CPU has 2 performance and 8 efficiency cores.

## Results (t/s, mean ± std)

| Threads | pp128 run A | pp128 run B | tg64 run A | tg64 run B |
|---|---|---|---|---|
| 1 | 48.77 ± 3.12 | 40.25 ± 1.23 | 9.82 ± 0.16 | 8.01 ± 0.06 |
| 2 | 70.84 ± 1.51 | 56.17 ± 3.38 | 11.77 ± 1.80 | 10.55 ± 0.31 |
| 4 | 56.92 ± 5.46 | 53.01 ± 0.69 | 12.41 ± 0.33 | 11.94 ± 0.64 |
| 6 | 69.21 ± 1.62 | 66.73 ± 3.82 | 8.46 ± 3.14 | 12.19 ± 1.16 |
| 8 | 39.35 ± 4.23 | 66.18 ± 2.07 | 9.32 ± 0.74 | 13.45 ± 0.39 |
| 12 | 22.41 ± 5.13 | 42.77 ± 2.72 | 0.59 ± 0.12 | 0.68 ± 0.08 |

## Predictions against results

- Prefill improves up to 8 to 12 threads: **wrong.** It never peaked at 12, which was the worst or near-worst in both runs.
- Decode plateaus around 4 to 6: **partly right.** Decode is flat-ish from 1 to 8 threads, and 1 thread is only 21 to 40% below the best.
- 12 threads may hurt: **right, and far worse than predicted.** Decode drops to about 0.6 t/s (about 20x below 4 threads) in both orders, including when 12 ran first.

## Findings that held in both orders

- 12 threads is harmful: decode about 0.6 t/s, prefill 22 to 43 t/s.
- 6 threads gives about 25% faster prefill than 4 (69.2 against 56.9 in run A, 66.7 against 53.0 in run B). Decode shows no consistent difference.
- The default `-t 4` used in Milestones 1 to 5 is not the best for prefill.

## Limitations

- Several cells differ 20 to 40% between the two runs (8 threads: pp128 39.35 against 66.18, tg64 9.32 against 13.45; 2 threads: pp128 70.84 against 56.17). That is far above the roughly 7% same-configuration noise seen on the server.
- The 5th and 6th positions in each sweep scored lower on prefill than the same thread counts earlier in the other sweep. A slowdown late in a roughly 5 minute run fits this. Untested.
- One replicate per order. Single machine, one prompt length.

## Open questions

- Why 12 threads collapses decode. Candidates, both untested: oversubscription on 12 logical CPUs, and the hybrid core layout that WSL hides.
- Why 6 threads beat 4 on prefill.
- Whether a slowdown late in a long run explains the order effects.
