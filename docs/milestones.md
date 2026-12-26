# Milestones

Plan and status. Commit-level detail and open issues live in `progress.md`.
Planned milestones may change as we learn things.

| # | Milestone | Status |
|---|---|---|
| 1 | Reproducible baseline | Done |
| 2 | Inference fundamentals | Done |
| 3 | Benchmark suite | Done |
| 4 | Inference serving | Done |
| 5 | Concurrency | Done |
| 6 | Performance experiments | Done |
| 7 | Reliability and troubleshooting | Planned |
| 8 | Final case study | Planned |

## 1. Reproducible baseline (done)
Objective: committed repo that rebuilds the setup, with captured logs and a first baseline.
Result: setup doc, run scripts, 5-run baseline (`docs/benchmark-results.md`).

## 2. Inference fundamentals (done)
Objective: explain tokenization, prefill vs decode and the KV cache using our own runs.
Result: `docs/inference-fundamentals.md`, prefill/decode measurements, KV cache formula verified against the log.

## 3. Benchmark suite (done)
Objective: repeatable harness with structured results, peak RAM and CPU.
Completion: one command runs the suite and writes timestamped JSON/CSV including peak RAM and CPU; the `llama-cli` vs `llama-bench` gap is explained or left open with evidence.
Result: `scripts/bench.sh` writes timestamped JSON plus a resource report. Peak RAM about 2 GiB, prefill plateau about 50 t/s, decode about 10 t/s. The llama-cli vs llama-bench gap is still open, with evidence in `docs/benchmark-results.md`.

## 4. Inference serving (done)
Objective: run `llama-server` on localhost, test the OpenAI-compatible API, understand request lifecycle.
Result: `scripts/serve.sh` starts a localhost-only server (verified with `ss`), chat completions tested with curl, response fields documented, TTFT measured through the streaming API (mean 0.74 s, 19-token prompt), request lifecycle read from the server log. Concurrency is untested (Milestone 5). See `docs/serving.md`.

## 5. Concurrency (done)
Objective: parallel requests, throughput and latency under load.
Result: `scripts/concurrency-suite.py` and `scripts/load.py` measure 1, 2 and 4 slots under 1, 2 and 4 clients. At 4 clients, 4 slots gave about 21 t/s and 5.6 s latency against about 9 t/s and 11 to 12 s for 1 slot, for about 13 MiB more RAM. Why 4 slots scale better than 2 is unexplained. See `docs/concurrency.md`.

## 6. Performance experiments (done)
Objective: controlled experiments on threads, quantization, context length, KV cache memory, prompt and generation length.
Result: thread sweep (12 threads collapses decode to about 0.6 t/s, the default 4 threads was never tuned), context sweep (KV cache is exactly 112 KiB per token, f16 confirmed, peak RSS about 1940 MiB plus the KV cache), quantization (Q8_0 is 1.69x the file of Q4_K_M but only about 20% slower at decode and 2.5x slower at prefill). Prompt-length and generation-length effects were covered by earlier data (Milestones 2 and 3). See `docs/experiments/`.

## 7. Reliability and troubleshooting (planned)
Objective: model load failures, memory exhaustion, server failure and recovery.

## 8. Final case study (planned)
Objective: consolidate results, document trade-offs and limitations, verify the setup rebuilds from scratch, write the report.
