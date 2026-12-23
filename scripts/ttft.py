#!/usr/bin/env python3
"""Usage: scripts/ttft.py [runs]
Measures time to first token through the streaming chat API (CSV on stdout)."""
import json, sys, time, urllib.request

URL = "http://127.0.0.1:8080/v1/chat/completions"
BODY = json.dumps({
    "messages": [{"role": "user", "content": "Explain what a CPU cache is in two sentences."}],
    "max_tokens": 32, "temperature": 0, "stream": True, "cache_prompt": False,
}).encode()
runs = int(sys.argv[1]) if len(sys.argv) > 1 else 5
fmt = lambda x: "none" if x is None else f"{x:.3f}"

print("run,first_data_s,first_token_s,total_s")
for i in range(1, runs + 1):
    req = urllib.request.Request(URL, data=BODY, headers={"Content-Type": "application/json"})
    t0 = time.perf_counter()
    first_data = first_tok = None
    with urllib.request.urlopen(req) as resp:
        for raw in resp:
            line = raw.decode().strip()
            if not line.startswith("data:") or line == "data: [DONE]":
                continue
            now = time.perf_counter() - t0
            if first_data is None:
                first_data = now
            chunk = json.loads(line[5:])
            choices = chunk.get("choices") or [{}]
            delta = choices[0].get("delta", {})
            if first_tok is None and (delta.get("content") or delta.get("reasoning_content")):
                first_tok = now
    print(f"{i},{fmt(first_data)},{fmt(first_tok)},{time.perf_counter() - t0:.3f}")
