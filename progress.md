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

## Milestone 3: Benchmark suite (2026-12-20)

- [x] `d0008af` docs: milestones plan and status (`docs/milestones.md`)
- [x] `c538941` feat: benchmark runner with timestamped JSON output (`scripts/bench.sh`)
- [x] `86226e9` feat: peak RAM and CPU per run (`/usr/bin/time -v`)
- [x] `52dd1fe` perf: suite results and tool discrepancy analysis (`docs/benchmark-results.md`, `benchmarks/results/`)

Findings (4 threads): prefill plateaus near 50 t/s from 128 tokens, decode about 9.4 to 11 t/s, peak RAM about 2.0 GiB (about 1 GiB headroom in WSL), average CPU about 319% of 400%. Resolved from earlier: peak RAM and CPU are now measured.

### Open issues
- `llama-cli` (prompt 22.8, generation 6.1 t/s) vs `llama-bench` (29.05, 9.89 t/s) in the same test shape. Not explained by test length, delays or `-v`. Candidates untested: context setup, sampling and terminal streaming.
- Decode at 128 tokens drifted about 9% between two suite runs. Cause not established.
- Peak RAM source (mapped model plus repacked weights) is a hypothesis, not verified.
- Average CPU includes model load and pauses, so it understates busy time during tests.
- The first suite run has no resource report.
- Still open from earlier: M1 generation outlier, decode memory-bandwidth bound (estimate only), KV cache f16 type inferred, TTFT not measured end to end.

## Milestone 4: Inference serving (2026-12-23)

- [x] `01fb145` feat: localhost-only serve script (`scripts/serve.sh`)
- [x] `0a2f149` docs: first chat completion and API response fields (`docs/serving.md`)
- [x] `059058e` perf: TTFT through the streaming API (`scripts/ttft.py`, `benchmarks/ttft-api-t4.csv`)
- [x] `5aa7d54` docs: request lifecycle from the server log

Findings: bind verified as 127.0.0.1:8080 with `ss`. Server applies the chat template (19 prompt tokens). Decode through the server was 10.16 t/s on one request, in line with `llama-bench` and above `llama-cli`. TTFT mean 0.74 s (median 0.67 s) for a 19-token prompt, and the first stream chunk arrives when prefill ends. curl's time to first byte is not TTFT (measured 2 to 17 ms).

### Open issues
- `llama-cli` vs `llama-bench`: the server agrees with `llama-bench`, so the slowdown looks specific to `llama-cli`. Cause still untested.
- Prefill was 15 t/s on the first request after startup and 30 to 42 t/s later. Cold start suspected, untested.
- Token text arrives about 0.21 s after the first chunk. Cause not established.
- Totals fell from 4.10 s to 3.14 s over five runs. Unexplained.
- Task IDs advance by 33 per request. Unexplained.
- Slot keeps 50 tokens after processing 51. Last-token hypothesis not verified.
- Prompt caching enabled (`cache_prompt: true`) is untested.
- Why the first server died is not proven. Likely its terminal was closed. A WSL restart also ends it, and the log records no shutdown.
- The loader warns about control-looking token `</s>`. Not investigated.
- Concurrency (`-np` above 1, queueing) is untested. Milestone 5.
- Earlier open issues from M1 to M3 remain (generation outlier, decode memory-bound estimate, KV element type inferred, peak RAM cause).

## Milestone 5: Concurrency (2026-12-24)

- [x] `b06ead0` feat: parameterize serve script with slots and context (`scripts/serve.sh`)
- [x] `4f8e842` feat: concurrent load test script (`scripts/load.py`)
- [x] `66d04f9` perf: 1 and 2 slots under concurrency (`scripts/concurrency-suite.py`, `benchmarks/results/`)
- [x] `d81bb28` perf: 4-slot runs and a 1-slot rerun
- [x] `9664f03` docs: concurrency results and lessons (`docs/concurrency.md`)

Findings (4 threads, 3 requests per client, 32 tokens, warm server): with 1 slot, requests queue and aggregate throughput stays near 9 t/s. With 4 slots and 4 clients, aggregate is 21.2 t/s (two runs, within 3%), latency 5.6 s against 11 to 12 s, TTFT 1.65 s against 8.6 to 9.4 s. Peak RSS 2170 MiB (1 slot) to 2183 MiB (4 slots). Same-configuration noise up to about 7%. Total context is divided across slots (2 slots: 1024 each, confirmed in the log).

### Open issues
- Single-client speed rose with slot count (8.6 to 11.5 t/s from 1 to 4 slots). A rerun ruled out time drift. Cause unknown.
- Why 4 slots scale far better than 2 (about 1.85x against 1.14x). Untested.
- Mechanism of the slow first run after startup. Untested.
- Total KV size with several slots was not read from the log. Behavior of requests longer than one slot's context is untested.
- Every request returned 30 stream chunks, not 32. Cause unknown.
- The commit that deleted 47 lines from `docs/serving.md` was fixed by amending, but its cause is unknown.
- Memory-bandwidth explanation for decode remains an estimate and is weaker after the 4-slot result.
- Earlier open issues from M1 to M4 remain (`llama-cli` slowdown, generation outlier, KV element type inferred, peak RAM cause, first-server death cause).

## Milestone 6: Performance experiments (2026-12-26)

- [x] `80129c7` perf: thread count sweep (`docs/experiments/threads.md`, `scripts/sweep-threads.sh`)
- [x] `a7b75d1` perf: KV cache size and memory across context lengths (`docs/experiments/context-kv.md`, `scripts/ctx-sweep.sh`)
- [x] `a78d85e` perf: Q4_K_M against Q8_0 (`docs/experiments/quantization.md`, `scripts/quant-bench.sh`, `scripts/guarded-run.sh`)

Findings: 12 threads collapses decode to about 0.6 t/s, reproduced in both sweep orders, and 6 threads gives about 25% faster prefill than the default 4. KV cache is exactly 112 KiB per token (56 to 896 MiB for contexts 512 to 8192), the cache type is f16 (confirmed from the log), and peak RSS is about 1940 MiB plus the KV cache. Q8_0 is 2.01 GiB (1.69x Q4_K_M) but decodes only about 20% slower, prefills 2.5x slower, and peaks only 0.2 to 0.3 GiB higher in RSS. At 8192 tokens, peak RSS is about 2.77 GiB, leaving about 150 MiB of the available memory.

### Open issues
- Why 12 threads collapses decode, and why 6 threads beat 4 on prefill. Untested candidates: hybrid P/E cores hidden by WSL, oversubscription.
- Thread sweep cells moved 20 to 40% with run order. Late-run slowdown suspected, untested.
- Why Q8_0 prefill is 2.5x slower than Q4_K_M, and whether Q8_0 has a repack buffer. Candidate: repacked CPU kernels. Untested.
- The constant of about 1940 MiB in peak RSS (beyond the 1056 MiB of weights in the log) is unexplained.
- The memory-bandwidth explanation for decode no longer holds as stated: effective rates were about 13.5 GiB/s (Q4_K_M) and about 18.4 GiB/s (Q8_0).
- Output quality across quantizations was not measured.
- A possible effect of generation length on `llama-cli` speed (16-token runs reached about 12 t/s, 64-token baselines 6 to 7 t/s) is untested.
- Earlier open issues remain (`llama-cli` slowdown, why 4 slots scale better than 2, single-client speed rising with slot count, M1 generation outlier, first-server death cause).
