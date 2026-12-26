# Experiment: context length vs KV cache and memory

**Question:** how do KV cache size and process memory depend on the context length (`-c`)?

**Variable:** `-c` in 512, 1024, 2048, 4096, 8192. Fixed: Qwen3-1.7B Q4_K_M, `llama-cli` with `-t 4 -n 16 -st -v`, prompt "Hi". Script: `scripts/ctx-sweep.sh` (stops if under 2400 MiB is available). Raw data: `benchmarks/ctx-kv-q4km.csv`. Logs are git-ignored.

**Hypotheses (before running):**
- KV size is linear in context: 112 KiB per token (28 layers x 2 x 1024 x 2 bytes), so 56, 112, 224, 448 and 896 MiB.
- The log prints the cache element type, expected f16.
- Peak RSS grows by about the KV increase (about 840 MiB from 512 to 8192), landing near 2.6 to 2.8 GiB at 8192. The alternative was that RSS barely grows because pages are not touched until used.

## Results

| Context | KV cache (MiB) | Peak RSS (KB) | Peak RSS (MiB) | RSS minus KV (MiB) |
|---|---|---|---|---|
| 512 | 56.00 | 2,043,424 | 1995.5 | 1939.5 |
| 1024 | 112.00 | 2,100,804 | 2051.6 | 1939.6 |
| 2048 | 224.00 | 2,215,604 | 2163.7 | 1939.7 |
| 4096 | 448.00 | 2,444,860 | 2387.6 | 1939.6 |
| 8192 | 896.00 | 2,903,328 | 2835.3 | 1939.3 |

## Predictions against results

- KV size linear at 112 KiB per token: **right**, all five sizes match exactly.
- Cache type f16: **right.** The log prints `K (f16)` and `V (f16)` at every size. This closes the open question from Milestone 2.
- RSS grows by the KV increase: **right.** Each step's RSS delta (56.0, 112.1, 223.9, 447.7 MiB) matches the KV delta (56, 112, 224, 448 MiB) within 0.3 MiB.
- 2.6 to 2.8 GiB at 8192: **right**, 2.77 GiB.

## Findings

- Peak RSS is about 1940 MiB plus 0.109 MiB per context token. The part that is not KV cache stayed constant to within 0.4 MiB across all sizes.
- The constant is larger than the weights in the load log (about 1056 MiB). The remainder is unexplained.
- At 8192 tokens, peak RSS is about 2.77 GiB, leaving about 150 MiB of the roughly 2987 MiB available at the start. Extrapolating the formula, the limit is about 9,500 tokens (untested). 16384 would need 1792 MiB of KV alone and does not fit.
- The context was allocated in full at startup, with only a 1 to 16 token prompt. Allocation does not depend on how many tokens are used.

## Limitations

- One run per context size. Memory is deterministic enough for this, but the generation speeds printed by these runs (8.8, 12.1, 12.5, 7.2, 12.3 t/s) are single, noisy values and are not used for conclusions.
- Single prompt, single slot, `llama-cli` only. The server's memory with several slots is in `docs/concurrency.md`.

## Open questions

- What makes up the constant 1940 MiB beyond the 1056 MiB of weights (mapped file pages, compute buffers, runtime). Untested.
- Whether the real limit is near 9,500 tokens as extrapolated. Untested.
- These 16-token runs reached about 12 t/s in three of five cases, while 64-token `llama-cli` baseline runs gave 6 to 7 t/s (different prompt too). Generation length may be a factor in the open `llama-cli` vs `llama-bench` discrepancy. Untested.
