#!/usr/bin/env bash
# luckypool miner control (racer). Modes: solo (no node; a found block pays the
# full reward minus 1%) or pool (PPLNS, 1%). Call synchronously — returns in ~2s,
# racer keeps running detached.   Usage: racer.sh run solo|pool | stop | status
set -u
DIR=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$DIR/payout.conf" ] && . "$DIR/payout.conf" 2>/dev/null
ADDR=${ADDR:-${BTX_PAYOUT_ADDR:-}}
WORKER=${WORKER:-$(hostname)}
POOL=${POOL:-btx-eu.lproute.com:8660}
BIN=${BIN:-$HOME/racer/racer/racer}
LOG="$DIR/racer.log"
MODEFILE="$DIR/racer.mode"
export LD_LIBRARY_PATH=/usr/lib/wsl/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}

case "${1:-status}" in
  stop)
    pkill -f "[r]acer -a btx" 2>/dev/null
    rm -f "$MODEFILE"
    echo "racer stopped"; exit 0 ;;
  status)
    if pgrep -f "[r]acer -a btx" >/dev/null; then
      echo "racer_running=yes"; echo "racer_mode=$(cat "$MODEFILE" 2>/dev/null || echo unknown)"
    else
      echo "racer_running=no"
    fi
    exit 0 ;;
  run|start)
    mode=${2:-solo}
    case "$mode" in solo|pool) ;; *) echo "mode must be solo or pool"; exit 2 ;; esac ;;
  *) echo "Usage: $0 [run solo|run pool|stop|status]"; exit 2 ;;
esac

[ -n "$ADDR" ] || { echo "no payout address set (payout.conf)"; exit 1; }
[ -x "$BIN" ] || { echo "racer binary missing: $BIN (run install)"; exit 1; }
pkill -f "[r]acer -a btx" 2>/dev/null && sleep 2
user="$ADDR.$WORKER"
[ "$mode" = "solo" ] && user="solo:$ADDR.$WORKER"
printf '%s\n' "$mode" > "$MODEFILE"
echo "[$(date '+%F %T')] starting racer $mode -> $POOL user=$user" >> "$LOG"
nohup "$BIN" -a btx -o "stratum+tcp://$POOL" -u "$user" -p x >> "$LOG" 2>&1 </dev/null &
sleep 2
pgrep -f "[r]acer -a btx" >/dev/null && echo "racer started: mode=$mode" || { echo "racer FAILED; see racer.log"; exit 1; }
