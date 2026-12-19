#!/usr/bin/env bash
# Usage: scripts/run-baseline.sh <run-name> [threads]
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="${1:?usage: run-baseline.sh <run-name> [threads]}"
THREADS="${2:-4}"
PROMPT="Explain what a CPU cache is in two sentences."

llama.cpp/build/bin/llama-cli \
  -m models/Qwen3-1.7B-Q4_K_M.gguf \
  -c 2048 -t "$THREADS" -n 64 -st \
  -v --log-file "logs/${NAME}.log" --log-timestamps \
  -p "$PROMPT" > /dev/null 2>&1

grep -a -E "(prompt eval|[^t] eval|total) time" "logs/${NAME}.log" | sed "s/.*| //"
