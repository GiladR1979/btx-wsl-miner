#!/usr/bin/env bash
# One-shot status probe for the GUI. Emits KEY=VALUE lines.
DIR=$(cd "$(dirname "$0")/.." && pwd)
echo "P_RACER=$(pgrep -f '[r]acer -a btx' >/dev/null 2>&1 && echo 1 || echo 0)"
echo "RMODE=$(cat "$DIR/racer.mode" 2>/dev/null || echo none)"
echo "RHS=$(grep -oE 'effective_rate=[0-9.]+' "$DIR/racer.log" 2>/dev/null | tail -1 | cut -d= -f2)"
echo "RAGE=$(( $(date +%s) - $(stat -c %Y "$DIR/racer.log" 2>/dev/null || date +%s) ))"
echo "P_DEXBTX=$(pgrep -f '[d]exbtx-miner' >/dev/null 2>&1 && echo 1 || echo 0)"
echo "DAGE=$(( $(date +%s) - $(stat -c %Y "$DIR/dexbtx.log" 2>/dev/null || date +%s) ))"
