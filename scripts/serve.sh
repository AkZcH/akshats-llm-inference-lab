#!/usr/bin/env bash
# Usage: scripts/serve.sh [threads]
# Starts llama-server on localhost only. Stop with Ctrl+C.
set -euo pipefail
cd "$(dirname "$0")/.."

THREADS="${1:-4}"

exec llama.cpp/build/bin/llama-server \
  -m models/Qwen3-1.7B-Q4_K_M.gguf \
  --host 127.0.0.1 --port 8080 \
  -c 2048 -np 1 -t "$THREADS" \
  --log-file logs/server.log --log-timestamps
