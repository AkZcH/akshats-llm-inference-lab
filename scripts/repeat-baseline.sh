#!/usr/bin/env bash
# Usage: scripts/repeat-baseline.sh <runs> <csv-path> [threads]
set -euo pipefail
cd "$(dirname "$0")/.."

RUNS="${1:?usage: repeat-baseline.sh <runs> <csv-path> [threads]}"
CSV="${2:?csv path required}"
THREADS="${3:-4}"

echo "run,threads,prompt_tps,gen_tps,total_ms" > "$CSV"
for i in $(seq 1 "$RUNS"); do
  out=$(scripts/run-baseline.sh "baseline-$i" "$THREADS" 2>/dev/null)
  p=$(echo "$out" | grep "prompt eval" | grep -oE '[0-9.]+ tokens per second' | cut -d' ' -f1)
  g=$(echo "$out" | grep -v "prompt" | grep "eval time" | grep -oE '[0-9.]+ tokens per second' | cut -d' ' -f1)
  t=$(echo "$out" | grep "total time" | grep -oE '= *[0-9.]+' | tr -d '= ')
  echo "$i,$THREADS,$p,$g,$t" >> "$CSV"
done
