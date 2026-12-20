#!/usr/bin/env bash
# Usage: scripts/bench.sh <label> [threads]
set -euo pipefail
cd "$(dirname "$0")/.."

LABEL="${1:?usage: bench.sh <label> [threads]}"
THREADS="${2:-4}"
OUT="benchmarks/results/$(date +%Y%m%d-%H%M%S)-${LABEL}.json"
TIME_OUT="${OUT%.json}.time.txt"

/usr/bin/time -v -o "$TIME_OUT" \
  llama.cpp/build/bin/llama-bench \
  -m models/Qwen3-1.7B-Q4_K_M.gguf \
  -t "$THREADS" -p 19,128,512 -n 32,128 -r 3 --delay 5 \
  -o json 2>/dev/null > "$OUT"

echo "$OUT"
python3 - "$OUT" << 'PY'
import json, sys
for r in json.load(open(sys.argv[1])):
    print(r.get("n_prompt"), r.get("n_gen"), round(r.get("avg_ts", 0), 2), round(r.get("stddev_ts", 0), 2))
PY
grep -E "Maximum resident|Percent of CPU|Elapsed" "$TIME_OUT"
