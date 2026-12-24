#!/usr/bin/env bash
# Usage: scripts/serve.sh [threads] [slots] [ctx]
# Starts llama-server on localhost only. Foreground: stop with Ctrl+C. Detached: pkill -f llama-server
set -euo pipefail
cd "$(dirname "$0")/.."

THREADS="${1:-4}"
SLOTS="${2:-1}"
CTX="${3:-2048}"

exec llama.cpp/build/bin/llama-server \
  -m models/Qwen3-1.7B-Q4_K_M.gguf \
  --host 127.0.0.1 --port 8080 \
  -c "$CTX" -np "$SLOTS" -t "$THREADS" \
  --log-file "logs/server-np${SLOTS}.log" --log-timestamps
