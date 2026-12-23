# Milestones

Plan and status. Commit-level detail and open issues live in `progress.md`.
Planned milestones may change as we learn things.

| # | Milestone | Status |
|---|---|---|
| 1 | Reproducible baseline | Done |
| 2 | Inference fundamentals | Done |
| 3 | Benchmark suite | Done |
| 4 | Inference serving | Done |
| 5 | Concurrency | Planned |
| 6 | Performance experiments | Planned |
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

## 5. Concurrency (planned)
Objective: parallel requests, throughput and latency under load.

## 6. Performance experiments (planned)
Objective: controlled experiments on threads, quantization, context length, KV cache memory, prompt and generation length.

## 7. Reliability and troubleshooting (planned)
Objective: model load failures, memory exhaustion, server failure and recovery.

## 8. Final case study (planned)
Objective: consolidate results, document trade-offs and limitations, verify the setup rebuilds from scratch, write the report.
