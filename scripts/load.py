#!/usr/bin/env python3
"""Usage: scripts/load.py <clients> <requests_per_client> [max_tokens]
Concurrent streaming chat requests. Per-request CSV on stdout, summary on stderr."""
import json, statistics, sys, threading, time, urllib.request

URL = "http://127.0.0.1:8080/v1/chat/completions"
clients = int(sys.argv[1])
per = int(sys.argv[2])
max_tokens = int(sys.argv[3]) if len(sys.argv) > 3 else 32
BODY = json.dumps({
    "messages": [{"role": "user", "content": "Explain what a CPU cache is in two sentences."}],
    "max_tokens": max_tokens, "temperature": 0, "stream": True, "cache_prompt": False,
}).encode()

rows, lock = [], threading.Lock()
barrier = threading.Barrier(clients)

def one(cid, rid):
    t0 = time.perf_counter()
    first, chunks, status = None, 0, "ok"
    try:
        req = urllib.request.Request(URL, data=BODY, headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=300) as resp:
            if resp.status != 200:
                status = f"http{resp.status}"
            for raw in resp:
                line = raw.decode().strip()
                if not line.startswith("data:") or line == "data: [DONE]":
                    continue
                delta = (json.loads(line[5:]).get("choices") or [{}])[0].get("delta", {})
                if delta.get("content") or delta.get("reasoning_content"):
                    chunks += 1
                    if first is None:
                        first = time.perf_counter() - t0
    except Exception as e:
        status = type(e).__name__
    total = time.perf_counter() - t0
    with lock:
        rows.append((cid, rid, first, total, chunks, status))

def worker(cid):
    barrier.wait()
    for rid in range(per):
        one(cid, rid)

threads = [threading.Thread(target=worker, args=(c,)) for c in range(clients)]
wall0 = time.perf_counter()
for t in threads:
    t.start()
for t in threads:
    t.join()
wall = time.perf_counter() - wall0

fmt = lambda x: "none" if x is None else f"{x:.3f}"
print("client,req,ttft_s,total_s,chunks,status")
for r in sorted(rows, key=lambda r: (r[0], r[1])):
    print(f"{r[0]},{r[1]},{fmt(r[2])},{r[3]:.3f},{r[4]},{r[5]}")

ok = [r for r in rows if r[5] == "ok" and r[2] is not None]
print(f"requests ok: {len(ok)}/{len(rows)}   wall: {wall:.2f}s", file=sys.stderr)
if ok:
    tokens = sum(r[4] for r in ok)
    print(f"tokens: {tokens}   aggregate: {tokens / wall:.2f} t/s", file=sys.stderr)
    print(f"latency mean/max: {statistics.mean(r[3] for r in ok):.2f}s / {max(r[3] for r in ok):.2f}s", file=sys.stderr)
    print(f"ttft mean/max: {statistics.mean(r[2] for r in ok):.2f}s / {max(r[2] for r in ok):.2f}s", file=sys.stderr)
