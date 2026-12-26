# Experiment: quantization (Q4_K_M vs Q8_0)

**Question:** how do model size, speed and memory change between Q4_K_M and Q8_0?

**Variable:** the model file. Fixed: Qwen3-1.7B, `llama-bench` pp128 and tg64, 4 threads, 3 repetitions, 3 s delay, llama.cpp 76559a2. Run order: Q4_K_M, Q8_0, Q8_0, Q4_K_M, to separate model effects from run-order effects. Scripts: `scripts/quant-bench.sh`, `scripts/guarded-run.sh`. Raw data: `benchmarks/results/*-quant-*.json` and `.time.txt`. F16 (about 3.4 GB) was excluded because it does not fit the 4 GB WSL limit.

**Hypotheses (before running):**
- Q8_0 file about 1.7 GiB (1.4x Q4_K_M).
- Decode 25 to 35% slower (revised to about 40% slower after the real file size, if decode is bandwidth-bound).
- Prefill within 20% of Q4_K_M.
- Peak RAM much higher (first 2.5 to 2.9 GiB, revised to about 2.1 to 2.2 GiB after a probe run).

## Results (mean ± std)

| Model | Run order | pp128 (t/s) | tg64 (t/s) | Peak RSS (KB) |
|---|---|---|---|---|
| Q4_K_M | 1st | 56.38 ± 1.79 | 11.97 ± 0.57 | 2,012,680 |
| Q8_0 | 2nd | 22.84 ± 0.95 | 9.12 ± 0.37 | 2,218,592 |
| Q8_0 | 3rd | 22.58 ± 0.75 | 9.18 ± 0.04 | 2,218,416 |
| Q4_K_M | 4th | 56.52 ± 4.00 | 10.77 ± 1.04 | 1,904,868 |

File sizes: Q4_K_M 1,282,439,264 bytes (1.19 GiB), Q8_0 2,165,039,200 bytes (2.01 GiB), ratio 1.69. Roughly 5.05 and 8.53 bits per parameter (file size divided by the 2.03 B parameter count that `llama-bench` reports, so approximate).

## Predictions against results

- Q8_0 file about 1.7 GiB: **wrong**, 2.01 GiB.
- Decode about 40% slower: **wrong.** Q8_0 is 0.76x to 0.85x depending on the pair (mean 9.15 against 11.37, 0.80x).
- Prefill within 20%: **wrong.** Q8_0 is 0.40x (22.7 against 56.4). Both orders agree.
- Peak RAM about 2.1 to 2.2 GiB: **right** (2.12 GiB for Q8_0, 1.82 to 1.92 GiB for Q4_K_M).

## Findings

- File size is a poor predictor of speed and memory. Q8_0 reads 1.69x the bytes per token but decodes only about 20% slower, and its peak RSS is only 0.2 to 0.3 GiB above Q4_K_M (against 0.83 GiB more file).
- Assuming one full weight read per generated token, the effective rate is about 13.5 GiB/s for Q4_K_M (11.37 x 1.19) and about 18.4 GiB/s for Q8_0 (9.15 x 2.01). Under a pure memory-bandwidth limit both would reach the same rate. The Milestone 2 estimate of about 11.8 GiB/s as a ceiling does not hold.
- Q8_0 prefill is 2.5x slower than Q4_K_M. Q4_K_M's load log showed a `CPU_REPACK` buffer (646 MiB) next to the mapped weights. Whether Q8_0 has one was not checked.
- Run order did not matter here: Q8_0 pairs agree within 1%, Q4_K_M prefill within 0.3%. Q4_K_M decode differed 10% between its two runs, and its peak RSS differed about 5%.
- Not measured: output quality (perplexity or sample answers). This experiment covers speed and memory only.

## Tool note

`scripts/guarded-run.sh` kills a command if system `MemAvailable` falls below a threshold. In the Q8_0 probe `MemAvailable` fell only 90 MiB while the process held about 2.1 GiB, because it counts file-backed page cache (the mapped model) as available. The guard understates memory pressure and only catches a real squeeze.

## Open questions

- Why Q8_0 prefill is 2.5x slower. Candidate: Q4_K_M's repacked CPU kernels. Untested.
- Why Q4_K_M peak RSS varied by about 100 MiB between identical runs.
- Whether Q8_0 has a repack buffer in its load log.
