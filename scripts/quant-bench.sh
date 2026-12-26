#!/usr/bin/env bash
# Usage: scripts/quant-bench.sh <label> <model-file> [threads]
set -euo pipefail
cd "$(dirname "$0")/.."

LABEL="${1:?label}"; MODEL="${2:?model file}"; THREADS="${3:-4}"
OUT="benchmarks/results/$(date +%Y%m%d-%H%M%S)-quant-${LABEL}.json"

/usr/bin/time -v -o "${OUT%.json}.time.txt" \
  llama.cpp/build/bin/llama-bench -m "$MODEL" -t "$THREADS" -p 128 -n 64 -r 3 --delay 3 \
  -o json 2>/dev/null > "$OUT"

python3 - "$OUT" "$LABEL" "${OUT%.json}.time.txt" << 'PY'
import json, sys
rows = json.load(open(sys.argv[1]))
rss = next(l.split()[-1] for l in open(sys.argv[3]) if "Maximum resident" in l)
for r in rows:
    kind = f"pp{r['n_prompt']}" if r.get("n_prompt") else f"tg{r['n_gen']}"
    print(f"{sys.argv[2]} {kind} {r['avg_ts']:.2f} +- {r['stddev_ts']:.2f}  size {r.get('model_size', 0) / 2**30:.2f} GiB  peak_rss_kb {rss}")
PY
