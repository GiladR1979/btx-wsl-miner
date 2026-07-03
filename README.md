# BTX WSL Miner

A minimal one-window GPU miner control panel for **BTX** (the post-quantum Bitcoin fork with
matmul proof-of-work) on **Windows + WSL2 + NVIDIA**. No node, no blockchain sync, no admin rights.

Three modes, one START button:

| Mode | Miner | Fee | How you get paid |
|---|---|---|---|
| **SOLO — luckypool** | [racer](https://btx.luckypool.io) | 1% | You keep the **full block reward** of every block *you* find. High variance — the app shows your expected blocks/day. |
| **POOL — luckypool** | racer | 1% | Steady PPLNS share of the pool's blocks, payouts every 2 h (min 1 BTX). |
| **POOL — minebtx** | [dexbtx-miner](https://minebtx.com) | low | Community PPLNS pool, weekly batched payouts. |

The panel live-updates: current activity (with a liveness heartbeat), hashrate, GPU load/temp/watts,
your address balance, and estimated blocks per day (solo).

## Requirements
- Windows 11 (or 10 21H2+) with **WSL2** and a Linux distro (`wsl --install -d Ubuntu`)
- **NVIDIA GPU** with a current Windows driver (CUDA passthrough into WSL is automatic)
- A BTX wallet address (`btx1...`) — the app pays mining rewards straight to it

## Install
```powershell
git clone https://github.com/GiladR1979/btx-wsl-miner.git
cd btx-wsl-miner
powershell -ExecutionPolicy Bypass -File install.ps1
```
This downloads the racer miner into WSL and puts a **BTX WSL Miner** shortcut on your Desktop.

For the **minebtx** mode, additionally install `dexbtx-miner` inside WSL following
[minebtx.com](https://minebtx.com) (skippable if you only use luckypool).

## Use
1. Double-click **BTX WSL Miner**
2. Paste **your** `btx1...` address into the Payout field
3. Pick a mode, press **START**

STOP halts the miners (WSL stays up; run `wsl --shutdown` if you also want its RAM back).
Closing the window does **not** stop mining. Nothing auto-starts on boot.

CLI: `powershell -File btx-miner.ps1 status|start|stop`

## Solo or pool?
Expected earnings are identical (hashrate ÷ network × ~1,054 blocks/day × reward). The difference
is variance: pool pays a steady drip; solo pays rare full-block lumps (~20 BTX). A single consumer
GPU typically means days-to-weeks between solo blocks — the Activity panel shows your live estimate.

## Security notes
- The racer binary is downloaded over HTTPS from luckypool (the pool's own miner). It is not
  open source — same trust model as most closed pool miners. Run it in WSL, judge for yourself.
- Your payout address is the only thing you enter, and it is public information by design.
  This app never touches wallets or private keys.

## AMD?
Not under WSL (no compute passthrough). racer supports Vulkan on native Linux/HiveOS — take the
same `racer.sh` command line there.

## License
MIT
