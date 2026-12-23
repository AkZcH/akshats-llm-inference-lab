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
