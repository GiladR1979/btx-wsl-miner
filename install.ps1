# BTX WSL Miner installer (no admin needed).
# 1) checks WSL2 + a distro, 2) installs the racer miner inside WSL,
# 3) creates the "BTX WSL Miner" desktop shortcut.
$ErrorActionPreference = 'Continue'
$AppDir = $PSScriptRoot

Write-Host "== BTX WSL Miner install =="
$wsl = ((& wsl.exe --status 2>$null | Out-String) -replace "`0","")
if (-not $wsl) {
    Write-Host "WSL not found. Install it first (admin PowerShell):  wsl --install" -ForegroundColor Red
    exit 1
}
& wsl.exe -e true 2>$null | Out-Null
$ok = (& wsl.exe -e bash -lc 'echo ok' 2>$null | Out-String) -replace "`0",""
if ($ok -notmatch 'ok') { Write-Host "No working WSL distro. Run:  wsl --install -d Ubuntu" -ForegroundColor Red; exit 1 }

$wp = ($AppDir -replace '\\','/')
$wslDir = ((& wsl.exe -e bash -lc "wslpath -a '$wp'" 2>$null | Out-String) -replace "`0","").Trim()
& wsl.exe -e bash -lc "sed -i 's/\r$//' '$wslDir/scripts/'*.sh; chmod +x '$wslDir/scripts/'*.sh; bash '$wslDir/scripts/install-wsl.sh'" 2>$null

$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'BTX WSL Miner.lnk'
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut($lnk)
$sc.TargetPath = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$sc.Arguments  = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $AppDir 'btx-miner.ps1')`""
$sc.WorkingDirectory = $AppDir
$sc.WindowStyle = 7
$sc.Description = 'BTX GPU miner (WSL): luckypool solo/pool + minebtx pool'
$sc.Save()

Write-Host ""
Write-Host "Done. Double-click 'BTX WSL Miner' on your Desktop," -ForegroundColor Green
Write-Host "enter YOUR btx1... payout address, pick a mode, press START." -ForegroundColor Green
Write-Host "(For the minebtx mode also install dexbtx-miner - see README.)"
