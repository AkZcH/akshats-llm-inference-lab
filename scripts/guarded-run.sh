#!/usr/bin/env bash
# Usage: scripts/guarded-run.sh <min_avail_mib> <command...>
# Kills the command if system MemAvailable falls below the threshold.
# Reports peak RSS (KB), minimum MemAvailable (MiB), peak swap used (MiB).
set -u
MIN="$1"; shift
/usr/bin/time -v -o /tmp/guarded.time "$@" > /tmp/guarded.out 2>/dev/null &
PID=$!
minavail=999999; maxswap=0; killed=0
while kill -0 "$PID" 2>/dev/null; do
  avail=$(awk '/^MemAvailable:/{print int($2/1024)}' /proc/meminfo)
  swap=$(awk '/^SwapTotal:/{t=$2} /^SwapFree:/{f=$2} END{print int((t-f)/1024)}' /proc/meminfo)
  [ "$avail" -lt "$minavail" ] && minavail=$avail
  [ "$swap" -gt "$maxswap" ] && maxswap=$swap
  if [ "$avail" -lt "$MIN" ]; then
    pkill -P "$PID" 2>/dev/null; kill "$PID" 2>/dev/null; killed=1; break
  fi
  sleep 0.3
done
wait "$PID" 2>/dev/null
rss=$(grep "Maximum resident" /tmp/guarded.time | awk '{print $NF}')
echo "peak_rss_kb=${rss:-none} min_avail_mib=$minavail peak_swap_mib=$maxswap killed=$killed"
cat /tmp/guarded.out
