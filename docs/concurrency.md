# Concurrency

Question: how does `llama-server` behave when several clients send requests at once, and what do extra slots buy?

## Method

`scripts/concurrency-suite.py <slots>` starts the server (`scripts/serve.sh 4 <slots> 2048`), sends warm-up requests (discarded), then runs `scripts/load.py` at 1, 2 and 4 simultaneous clients with 3 requests each. Every request: the same 19-token prompt, 32 max tokens, streaming, `cache_prompt: false`, `-t 4`. Peak server RAM is the process high-water mark (`VmHWM`). Failed requests are counted separately (all runs below: no failures). Raw data: `benchmarks/results/*-conc-np*.csv`.

`-c 2048` is the total context and is divided across slots: 2048 per slot with 1 slot, 1024 with 2, 512 with 4 (confirmed for 2 slots in the startup log). Our requests are about 51 tokens, so they fit in every case. Longer requests are untested.

## Results (aggregate t/s, latency mean/max s, TTFT mean/max s)

| Slots | Clients | Aggregate | Latency | TTFT |
|---|---|---|---|---|
| 1 | 1 | 8.58 / 8.97 | 3.50 / 3.76, 3.35 / 3.56 | 0.71 / 0.76, 0.78 / 0.92 |
| 1 | 2 | 8.76 / 9.40 | 6.33 / 7.36, 5.78 / 6.90 | 3.63 / 4.61, 3.21 / 3.89 |
| 1 | 4 | 9.48 / 8.80 | 11.11 / 12.85, 12.10 / 14.51 | 8.61 / 10.34, 9.38 / 11.65 |
| 2 | 1 | 9.50 | 3.16 / 3.22 | 0.67 / 0.70 |
| 2 | 2 | 11.02 | 5.43 / 5.47 | 1.33 / 1.48 |
| 2 | 4 | 10.83 | 10.21 / 11.52 | 5.79 / 7.12 |
| 4 | 1 | 11.37 / 11.47 | 2.64 / 2.79, 2.62 / 2.62 | 0.55 / 0.56, 0.54 / 0.56 |
| 4 | 2 | 13.59 / 13.24 | 4.40 / 4.44, 4.52 / 4.57 | 1.04 / 1.09, 1.10 / 1.17 |
| 4 | 4 | 21.26 / 21.13 | 5.63 / 5.69, 5.66 / 5.82 | 1.65 / 1.72, 1.65 / 1.72 |

Two values in a cell are two separate suite runs (1 slot: first run, then a rerun at the end of the session; 4 slots: two consecutive runs). Peak RSS: 2170 MiB (1 slot), 2172 to 2173 MiB (2 slots), 2183 MiB (4 slots).

## Observations

- With 1 slot, requests queue. Aggregate throughput stays near 9 t/s whatever the client count (8.6 to 9.5), and TTFT grows with queue position (worst 11.65 s at 4 clients).
- With 4 slots and 4 clients, nobody waits: 21.2 t/s (about 2.4x the 1-slot figure), latency about 5.6 s (about half), TTFT 1.65 s (about 5x lower). The two 4-slot runs agree within 3% at 4 clients.
- Scaling from 1 to 4 clients within one suite: about 1.0x to 1.1x with 1 slot, 1.14x with 2 slots, about 1.85x with 4 slots.
- RAM cost of extra slots was small here (2170 to 2183 MiB). Total KV size was not read from the log, so "KV stays near 224 MiB" is unverified.
- Same-configuration noise: up to about 7% between reruns (1 slot, 1 to 4 clients).
- The first run after server startup was slow: 2 clients on a fresh 2-slot server gave TTFT 4.26 s, latency 8.88 s and 6.75 t/s, against 1.37 s, 5.69 s and 10.50 t/s on the same server when warm. Mechanism untested. The suite now sends warm-up requests first.
- Every request returned 30 stream chunks, not 32. Cause unknown, so chunk-based throughput understates tokens a little. It is the same everywhere, so comparisons hold.

## Open questions

- A single client ran faster on servers with more slots (about 8.6 to 9.0 t/s with 1 slot, 9.5 with 2, 11.4 to 11.5 with 4). A rerun at the end of the session ruled out time drift. Cause unknown. The per-slot context (2048, 1024, 512) is one untested candidate.
- Why 4 slots scale far better than 2 (1.85x against 1.14x). Not explained. Memory bandwidth, batching across slots and hybrid P/E core scheduling are untested candidates.
- Behavior of requests longer than one slot's context.
- Slot counts above 4, and other thread counts.
