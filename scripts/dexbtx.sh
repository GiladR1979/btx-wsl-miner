#!/usr/bin/env bash
# minebtx pool miner control (dexbtx-miner). PPLNS on pool.minebtx.com:3333.
# Writes a minimal config with your payout address, then runs the miner detached.
#   Usage: dexbtx.sh run | stop | status
set -u
DIR=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$DIR/payout.conf" ] && . "$DIR/payout.conf" 2>/dev/null
ADDR=${ADDR:-${BTX_PAYOUT_ADDR:-}}
WORKER=${WORKER:-$(hostname)}
BIN=${BIN:-$HOME/.local/bin/dexbtx-miner}
CFG="$HOME/.dexbtx-miner/config.yaml"
LOG="$DIR/dexbtx.log"
export BTX_MATMUL_BACKEND=${BTX_MATMUL_BACKEND:-cuda}

case "${1:-status}" in
  stop)
    pkill -f "[d]exbtx-miner" 2>/dev/null; pkill -f "[b]tx-gbt-solve" 2>/dev/null
    echo "dexbtx miner stopped"; exit 0 ;;
  status)
    pgrep -f "[d]exbtx-miner" >/dev/null && echo "dexbtx_running=yes" || echo "dexbtx_running=no"
    exit 0 ;;
  run|start) ;;
  *) echo "Usage: $0 [run|stop|status]"; exit 2 ;;
esac

[ -n "$ADDR" ] || { echo "no payout address set (payout.conf)"; exit 1; }
[ -x "$BIN" ] || { echo "dexbtx-miner missing: $BIN — install it per https://minebtx.com"; exit 1; }
mkdir -p "$(dirname "$CFG")"
# Update (or create) only the fields we own; keep existing tuning if present.
if [ -f "$CFG" ]; then
  sed -i -E "s|^payout_address:.*|payout_address: $ADDR|; s|^worker_name:.*|worker_name: $WORKER|; s|^pool_host:.*|pool_host: pool.minebtx.com|; s|^pool_port:.*|pool_port: 3333|" "$CFG"
else
  cat > "$CFG" <<EOF
pool_host: pool.minebtx.com
pool_port: 3333
pool_tls: false
payout_address: $ADDR
worker_name: $WORKER
solver_backend: cuda
log_level: INFO
EOF
fi
pkill -f "[d]exbtx-miner" 2>/dev/null && sleep 2
echo "[$(date '+%F %T')] starting dexbtx-miner -> pool.minebtx.com:3333 addr=$ADDR" >> "$LOG"
nohup "$BIN" --config "$CFG" >> "$LOG" 2>&1 </dev/null &
sleep 2
pgrep -f "[d]exbtx-miner" >/dev/null && echo "dexbtx miner started" || { echo "dexbtx FAILED; see dexbtx.log"; exit 1; }
