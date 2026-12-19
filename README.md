# local-llm-inference-lab

Reproducible, measured study of CPU-only LLM inference with llama.cpp. The goal is to build, benchmark, serve and troubleshoot a quantized model under tight memory limits, and to document what the measurements show.

## Environment

| Item | Value |
|---|---|
| Hardware | Intel Core i7-1255U (12 threads), Intel Iris Xe (unused), 16 GB RAM |
| Platform | Ubuntu 24.04 on WSL2, memory capped at 4 GB (about 3.8 GiB visible) |
| Runtime | llama.cpp commit `76559a2`, CPU backend, built from source |
| Model | Qwen3-1.7B, Q4_K_M GGUF (1.2 GB) |

Full build and run steps: [docs/setup.md](docs/setup.md).

## Baseline (Milestone 1)

Context 2048, 4 threads, 64 generated tokens, 5 runs. Raw data in `benchmarks/`.

| Metric | Mean | Range |
|---|---|---|
| Prompt processing | 22.8 t/s | 22.6 to 23.2 |
| Generation | 6.1 t/s | 4.5 to 6.8 |

Memory at 2048 context: about 1.05 GiB weights plus 224 MiB KV cache.

Prompt processing is stable. Generation varies, with one slow run whose cause is not yet established. Details in [docs/benchmark-results.md](docs/benchmark-results.md).

## Repository layout

| Path | Contents |
|---|---|
| `docs/` | Setup record and benchmark results |
| `scripts/` | Run and benchmark scripts |
| `benchmarks/` | Measured results (CSV) |
| `progress.md` | Milestone tracking and open issues |
| `models/`, `logs/`, `llama.cpp/` | Git-ignored: weights, run logs, upstream source |

## Roadmap

Done: baseline and observability. Planned: inference fundamentals (tokenization, prefill vs decode, KV cache), a benchmark suite, `llama-server` with concurrency tests, controlled experiments (threads, quantization, context length), failure modes, and a final report.

## Principles

All numbers come from actual runs on this machine. Nothing is estimated or taken from other hardware.
