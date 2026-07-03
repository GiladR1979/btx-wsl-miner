#!/usr/bin/env bash
# WSL-side installer: downloads the racer miner from luckypool.
# dexbtx-miner (for the minebtx mode) has its own installer — see README.
set -u
RACER_VER=${RACER_VER:-0.4.8}
URL="https://btx.luckypool.io/racer/racer-${RACER_VER}.tar.gz"
DEST="$HOME/racer"

if [ -x "$DEST/racer/racer" ]; then
  echo "racer already installed at $DEST/racer/racer"
else
  echo "downloading racer ${RACER_VER} from luckypool..."
  mkdir -p "$DEST" && cd "$DEST" || exit 1
  curl -fsSL --max-time 300 -o racer.tar.gz "$URL" || { echo "download failed: $URL"; exit 1; }
  tar xzf racer.tar.gz || { echo "extract failed"; exit 1; }
  [ -x "$DEST/racer/racer" ] && echo "racer installed." || { echo "unexpected archive layout"; exit 1; }
fi

# CUDA sanity (NVIDIA driver on Windows exposes libcuda inside WSL)
if [ -e /usr/lib/wsl/lib/libcuda.so.1 ]; then
  echo "CUDA passthrough: OK"
else
  echo "WARNING: /usr/lib/wsl/lib/libcuda.so.1 not found — install the NVIDIA Windows driver (GPU mining needs it)."
fi
echo "done."
