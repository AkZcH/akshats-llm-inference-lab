# Serving

## Starting the server

`scripts/serve.sh [threads]` runs `llama-server` in the foreground. Stop it with Ctrl+C.

| Flag | Value | Why |
|---|---|---|
| `--host` | 127.0.0.1 | Localhost only. Set explicitly. |
| `--port` | 8080 | Default in this build is 9931. |
| `-c` | 2048 | Default is the model's own context (40960 trained), which would allocate a far larger KV cache. |
| `-np` | 1 | One request slot. Default is auto. Concurrency is tested in Milestone 5. |
| `-t` | 4 | Same thread count as the baseline. |

Verified in a second terminal:
- `ss -ltn | grep 8080` shows `127.0.0.1:8080`, not `0.0.0.0`.
- `curl -s http://127.0.0.1:8080/health` returns `{"status":"ok"}`.

Startup log: 1 slot, 2048 context per slot, listening about 7.7 s after launch (log timestamps, one start). The server warns that no API key is set and CORS allows all origins, which is acceptable only because it is bound to localhost. The loader also warned about a control-looking token (`</s>`), not investigated.

## First chat completion

    curl -s http://127.0.0.1:8080/v1/chat/completions -H "Content-Type: application/json" \
      -d '{"messages":[{"role":"user","content":"Explain what a CPU cache is in two sentences."}],"max_tokens":64,"temperature":0}'

Observed response (full output in `logs/chat-01.json`, git-ignored):

| Field | Value | Meaning |
|---|---|---|
| `choices[0].finish_reason` | `length` | Generation stopped at `max_tokens`, not at a natural end. |
| `choices[0].message.content` | empty | The answer text. Empty because the budget ran out during thinking. |
| `choices[0].message.reasoning_content` | thinking text | Qwen3's reasoning, returned separately from the answer. |
| `usage.prompt_tokens` | 19 | Same as `llama-cli`. The server applies the chat template. |
| `usage.completion_tokens` | 64 | Generated tokens. |
| `usage.prompt_tokens_details.cached_tokens` | 0 | No prompt-cache reuse on the first request. |
| `timings.prompt_n` / `prompt_ms` | 19 / 1264 ms | Prefill. |
| `timings.prompt_per_second` | 15.03 | Prefill throughput. |
| `timings.predicted_n` / `predicted_ms` | 64 / 6200 ms | Decode. |
| `timings.predicted_per_second` | 10.16 (98.4 ms per token) | Decode throughput. |

Observations (one request, so treat as indicative):
- Decode speed through the server (10.16 t/s) matches `llama-bench` (about 9.4 to 11 t/s), not `llama-cli` (6.1 t/s), with the same `-c 2048 -t 4`.
- Prefill of 15.03 t/s on 19 tokens was slower than `llama-bench` (29 to 33 t/s) and `llama-cli` (22.8 t/s). First request after startup. Cause not established.
- The `timings` block gives per-request prefill and decode figures, so request-level speed needs no external timer.

## Time to first token (TTFT) through the API

Method: `scripts/ttft.py` streams `/v1/chat/completions` (`stream: true`, `cache_prompt: false`, 32 tokens, 19-token prompt) and timestamps two events: the first stream chunk (`first_data`) and the first chunk carrying token text (`first_token`). Raw data: `benchmarks/ttft-api-t4.csv`. Server prefill times are from `logs/server.log` for the same five requests.

| Run | first_data (s) | Server prefill (ms) | first_token (s) | Total (s) |
|---|---|---|---|---|
| 1 | 0.638 | 609 | 0.887 | 4.103 |
| 2 | 0.496 | 493 | 0.657 | 3.782 |
| 3 | 0.638 | 632 | 0.859 | 3.426 |
| 4 | 0.472 | 467 | 0.672 | 3.279 |
| 5 | 0.454 | 450 | 0.612 | 3.141 |

Mean TTFT 0.74 s (median 0.67 s, range 0.61 to 0.89 s). Mean prefill 530 ms.

Observations:
- The first chunk arrives when prefill ends: `first_data` is within 3 to 29 ms of the server-logged prefill time in every run.
- Token text arrives 0.16 to 0.28 s after prefill ends (mean about 0.21 s), roughly two decode steps at about 98 ms. Cause not established.
- Prefill through the server ran at 30 to 42 t/s on 19 tokens, in line with `llama-bench`. The 15 t/s on the first request after startup may be a cold-start effect (not tested).
- Totals fell from 4.10 s to 3.14 s over the five runs, and prefill trended faster. Unexplained.
- `curl -w %{time_starttransfer}` is not TTFT. It measured 2 to 17 ms, which is the time to the response headers.

## Operating notes

- Started in the foreground, the server dies when its terminal closes. Start it detached with `nohup scripts/serve.sh > logs/server.out 2>&1 &`, then check `/health`.
- A WSL restart also ends it. The server log records no shutdown message.

## Request lifecycle (observed in logs/server.log)

One request, run 5 of the TTFT test (task 297), server started with `-np 1`:

    request arrives (HTTP, not logged at default verbosity)
      -> slot select: slot 0 chosen by longest-common-prefix similarity with its cached tokens
      -> launch_slot_: the slot starts processing the task
      -> prefill: 19 prompt tokens in 450 ms (42 t/s)
      -> decode: 32 tokens in 2686 ms (11.5 t/s), streamed to the client as produced
      -> print_timing: summary, total 3135 ms for 51 tokens
      -> slot release: slot freed, its token cache kept (n_tokens = 50)

Observations:
- At default verbosity the log shows slot events only. I expected an HTTP request line (method, path, status) and was wrong.
- Slot selection compares the new prompt with each slot's cached tokens (`f_sim_best = 1.000` here, identical prompt). With one slot there is no real choice.
- All 19 prompt tokens were evaluated despite 100% similarity, which confirms `cache_prompt: false` took effect. The behavior with caching on is not tested.
- The slot keeps 50 tokens after release while the request processed 51 (19 prompt plus 32 generated). The last sampled token is probably not stored. Not verified.
- Task IDs advance by 33 per request here (165, 198, 231, 264, 297). Cause not established, so they are not request counts.
- The model is loaded once, at startup (listening about 7.7 s after launch), and the process keeps serving. `llama-cli` pays the load on every invocation.
- With `-np 1` there is one slot, so concurrent requests are expected to queue. Not tested yet (Milestone 5).

## Slots and context

`scripts/serve.sh [threads] [slots] [ctx]` (defaults 4, 1, 2048). The log goes to `logs/server-np<slots>.log`, so runs with different slot counts do not mix.

Observed at startup with `-np 2 -c 2048`: `n_slots = 2`, `n_ctx_slot = 1024`. The total context is divided across slots (predicted, then confirmed). With `-np 1` the single slot has 2048.

Not yet established:
- Total KV cache size with 2 slots (the KV buffer line was not captured).
- Behavior of a request longer than one slot's context (not tested).
- Server RAM per slot count. System-wide `free -h` after the 2-slot start showed 1.8 GiB used and 2.0 GiB available, which includes page cache. Per-process peak RAM comes with the load test.
