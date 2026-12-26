#!/usr/bin/env bash
# Usage: scripts/ctx-sweep.sh [ctx sizes, space-separated]
set -euo pipefail
cd "$(dirname "$0")/.."

SIZES="${*:-512 1024 2048 4096 8192}"
OUT="benchmarks/ctx-kv-q4km.csv"
echo "ctx,kv_mib,peak_rss_kb" > "$OUT"

for c in $SIZES; do
  avail=$(free -m | awk '/^Mem:/{print $7}')
  if [ "$avail" -lt 2400 ]; then
    echo "stop: only ${avail} MiB available before ctx=$c"
    break
  fi
  /usr/bin/time -v -o "logs/ctx-$c.time.txt" \
    llama.cpp/build/bin/llama-cli -m models/Qwen3-1.7B-Q4_K_M.gguf \
    -c "$c" -t 4 -n 16 -st -v --log-file "logs/ctx-$c.log" -p "Hi" > /dev/null 2>&1 || true
  kv=$(grep -a -o "KV buffer size = *[0-9.]*" "logs/ctx-$c.log" | awk '{print $NF}' | sort -n | tail -1)
  rss=$(grep "Maximum resident" "logs/ctx-$c.time.txt" | awk '{print $NF}')
  echo "$c,${kv:-none},${rss:-none}" >> "$OUT"
  grep -a -E "K \(|V \(" "logs/ctx-$c.log" | head -1 | cut -c1-170
done
echo "---"
cat "$OUT"
