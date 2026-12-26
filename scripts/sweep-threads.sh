#!/usr/bin/env bash
# Usage: scripts/sweep-threads.sh [thread-list, comma-separated]
set -euo pipefail
cd "$(dirname "$0")/.."

LIST="${1:-1,2,4,6,8,12}"
OUT="benchmarks/results/$(date +%Y%m%d-%H%M%S)-threads.json"

llama.cpp/build/bin/llama-bench \
  -m models/Qwen3-1.7B-Q4_K_M.gguf \
  -t "$LIST" -p 128 -n 64 -r 3 --delay 3 \
  -o json 2>/dev/null > "$OUT"

echo "$OUT"
python3 - "$OUT" << 'PY'
import json, sys
for r in json.load(open(sys.argv[1])):
    kind = f"pp{r['n_prompt']}" if r.get("n_prompt") else f"tg{r['n_gen']}"
    print(r.get("n_threads"), kind, round(r["avg_ts"], 2), round(r["stddev_ts"], 2))
PY
