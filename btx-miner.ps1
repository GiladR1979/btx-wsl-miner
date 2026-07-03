<#
  BTX WSL Miner — minimal GPU miner control panel for Windows + WSL2 + NVIDIA.

  Modes:
    SOLO  - luckypool (racer): no node; a block you find pays the full reward minus 1%
    POOL  - luckypool (racer): PPLNS, 1% fee, payouts every 2h
    POOL  - minebtx (dexbtx-miner): community PPLNS pool

  No admin required. CLI self-test:  powershell -File btx-miner.ps1 status|start|stop
#>

$AppDir = $PSScriptRoot
$PAYOUT_CONF = Join-Path $AppDir 'payout.conf'
$MODE_FILE   = Join-Path $AppDir 'gui-mode.txt'
$GUI_LOG     = Join-Path $AppDir 'gui.log'
$LUCKY_BLOCKTIME = 82.0
$ErrorActionPreference = 'SilentlyContinue'

# ---------------------------------------------------------------- helpers ----
function Invoke-Wsl { param([string]$Cmd)
    try { $o = (& wsl.exe -e bash -lc $Cmd 2>$null | Out-String) } catch { $o = '' }
    return ($o -replace "`0","")
}
function Get-WslDir {
    if (-not $script:wslDir) {
        $p = $AppDir -replace '\\','/'
        $script:wslDir = (Invoke-Wsl "wslpath -a '$p'").Trim()
    }
    return $script:wslDir
}
function Parse-KV { param([string]$Text)
    $h=@{}; foreach ($ln in ($Text -split "`n")) { if ($ln -match '^\s*([A-Za-z0-9_]+)=(.*?)\s*$') { $h[$Matches[1]]=$Matches[2] } }
    return $h
}
function Get-PayoutAddr {
    if (Test-Path $PAYOUT_CONF) {
        foreach ($ln in @(Get-Content $PAYOUT_CONF)) { if ($ln -match '^\s*BTX_PAYOUT_ADDR=(\S+)') { return $Matches[1] } }
    }
    return ''
}
function Set-PayoutAddr { param([string]$Addr)
    Invoke-Wsl ("printf 'BTX_PAYOUT_ADDR=%s\n' '" + $Addr + "' > '" + (Get-WslDir) + "/payout.conf'") | Out-Null
    $script:PayoutAddr = $Addr
}
function NowMs { return [long]([DateTime]::UtcNow.Ticks / 10000) }

function Get-Status {
    $s = [ordered]@{ Wsl=$false; Mining=$false; Mode='-'; Hashrate='-'; HsRaw=0.0; EstDay=0.0; Phase='WSL stopped - press START'; Gpu='GPU  --' }
    $g = (& nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,power.draw --format=csv,noheader,nounits 2>$null | Out-String).Trim()
    if ($g) { $p=$g.Split(','); $s.Gpu=('GPU  {0}%   {1}C   {2} W' -f $p[0].Trim(),$p[1].Trim(),[int][double]$p[2].Trim()) }
    $running = ((& wsl.exe --list --running 2>$null | Out-String) -replace "`0","")
    if ($running -notmatch '\S\s*\S') { return $s }   # header-only = nothing running
    $s.Wsl = $true
    $f = Parse-KV (Invoke-Wsl ("bash '" + (Get-WslDir) + "/scripts/probe.sh'"))
    if ($f.P_RACER -eq '1') {
        $mode = if ($f.RMODE -match 'pool') {'pool'} else {'solo'}
        $s.Mining=$true; $s.Mode="luckypool-$mode"
        try { $s.HsRaw=[double]$f.RHS } catch {}
        $s.Hashrate = if ($s.HsRaw -gt 0) {('{0:N0} H/s' -f $s.HsRaw)} else {'warming up...'}
        $s.Phase = if ($mode -eq 'solo') {'MINING SOLO on luckypool - a found block pays the full reward (-1%)'}
                   else {'MINING pool on luckypool (PPLNS, 1%)'}
        $rage=[int64]("0"+($f.RAGE -replace '\D',''))
        if ($rage -lt 180) { $s.Phase += '  [alive]' } elseif ($rage -gt 360) { $s.Phase += "  [!] miner silent ${rage}s" }
        if ($s.HsRaw -gt 0 -and $script:luckyNet -gt 0) { $s.EstDay = (86400.0/$LUCKY_BLOCKTIME)*$s.HsRaw/$script:luckyNet }
    } elseif ($f.P_DEXBTX -eq '1') {
        $s.Mining=$true; $s.Mode='minebtx-pool'
        $s.Hashrate='see pool dashboard'
        $s.Phase='MINING pool on minebtx (PPLNS)'
        $dage=[int64]("0"+($f.DAGE -replace '\D',''))
        if ($dage -lt 180) { $s.Phase += '  [alive]' } elseif ($dage -gt 360) { $s.Phase += "  [!] miner silent ${dage}s" }
    } else {
        $s.Phase='Stopped - no miner running'
    }
    return $s
}

function Start-Mode { param([int]$Idx)
    $w = Get-WslDir
    Invoke-Wsl ("sed -i 's/\r$//' '$w/scripts/'*.sh 2>/dev/null; chmod +x '$w/scripts/'*.sh") | Out-Null
    Invoke-Wsl ("bash '$w/scripts/racer.sh' stop >/dev/null 2>&1; bash '$w/scripts/dexbtx.sh' stop >/dev/null 2>&1; true") | Out-Null
    switch ($Idx) {
        0 { return Invoke-Wsl ("bash '$w/scripts/racer.sh' run solo 2>&1") }
        1 { return Invoke-Wsl ("bash '$w/scripts/racer.sh' run pool 2>&1") }
        2 { return Invoke-Wsl ("bash '$w/scripts/dexbtx.sh' run 2>&1") }
    }
}
function Stop-All {
    $w = Get-WslDir
    Invoke-Wsl ("bash '$w/scripts/racer.sh' stop; bash '$w/scripts/dexbtx.sh' stop") | Out-Null
}

# ------------------------------------------------------------- CLI mode ----
if ($args.Count -ge 1 -and $args[0] -in @('status','start','stop')) {
    switch ($args[0]) {
        'start' {
            $idx=0; if (Test-Path $MODE_FILE) { try { $idx=[int](Get-Content $MODE_FILE -First 1) } catch {} }
            Start-Mode $idx
        }
        'stop'  { Stop-All; 'stopped' }
        default { $s=Get-Status; "Wsl=$($s.Wsl) Mode=$($s.Mode) Mining=$($s.Mining) | $($s.Hashrate) | $($s.Gpu)`nActivity: $($s.Phase)`nPayout: $(Get-PayoutAddr)" }
    }
    exit 0
}

# -------------------------------------------------------------- GUI mode ----
trap {
    try { Add-Type -AssemblyName System.Windows.Forms } catch {}
    [System.Windows.Forms.MessageBox]::Show("BTX Miner failed to start:`n`n$($_.Exception.Message)",'BTX WSL Miner') | Out-Null
    exit 1
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# newest instance wins; abandoned mutex (killed predecessor) counts as acquired
Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*btx-miner.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
$script:mux = New-Object System.Threading.Mutex($false,'Global\BtxWslMinerLean')
$acq=$false
for ($i=0; $i -lt 10 -and -not $acq; $i++) {
    try { $acq=$script:mux.WaitOne(200,$false) } catch [System.Threading.AbandonedMutexException] { $acq=$true }
    if (-not $acq) { Start-Sleep -Milliseconds 200 }
}

# self-healing desktop shortcut (no admin needed)
try {
    $lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'BTX WSL Miner.lnk'
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($lnk)
    $sc.TargetPath = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $sc.Arguments  = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $AppDir 'btx-miner.ps1')`""
    $sc.WorkingDirectory = $AppDir
    $sc.WindowStyle = 7
    $sc.Save()
} catch {}

& wsl.exe -e true 2>$null | Out-Null
$script:luckyNet = 180000000.0
$script:PayoutAddr = Get-PayoutAddr

$cBg=[System.Drawing.Color]::FromArgb(26,28,35); $cPanel=[System.Drawing.Color]::FromArgb(22,33,62)
$cAccent=[System.Drawing.Color]::FromArgb(76,209,121); $cRed=[System.Drawing.Color]::FromArgb(233,69,96)
$cYellow=[System.Drawing.Color]::FromArgb(236,201,92); $cGray=[System.Drawing.Color]::FromArgb(168,173,184)

$form = New-Object System.Windows.Forms.Form
$form.Text = "BTX WSL Miner - build $((Get-Item $PSCommandPath).LastWriteTime.ToString('MM-dd HH:mm'))"
$form.ClientSize = New-Object System.Drawing.Size(470,360)
$form.StartPosition='CenterScreen'; $form.FormBorderStyle='FixedSingle'; $form.MaximizeBox=$false
$form.BackColor=$cBg; $form.Font=New-Object System.Drawing.Font('Segoe UI',9)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.SetBounds(20,12,430,34); $lblStatus.TextAlign='MiddleCenter'
$lblStatus.Font=New-Object System.Drawing.Font('Segoe UI',17,[System.Drawing.FontStyle]::Bold)
$lblStatus.Text='...'; $form.Controls.Add($lblStatus)

$panel = New-Object System.Windows.Forms.Panel
$panel.SetBounds(16,52,438,132); $panel.BackColor=$cPanel; $panel.BorderStyle='FixedSingle'
$form.Controls.Add($panel)
function New-Row { param($Label,$Y)
    $l=New-Object System.Windows.Forms.Label; $l.SetBounds(12,$Y,102,20); $l.Text=$Label; $l.ForeColor=$cGray; $panel.Controls.Add($l)
    $v=New-Object System.Windows.Forms.Label; $v.SetBounds(114,$Y,314,20); $v.Text='...'
    $v.ForeColor=[System.Drawing.Color]::White; $v.Font=New-Object System.Drawing.Font('Segoe UI',9,[System.Drawing.FontStyle]::Bold)
    $panel.Controls.Add($v); return $v
}
$valAct  = New-Row 'Activity'  8
$valAct.Font=New-Object System.Drawing.Font('Segoe UI',8.25,[System.Drawing.FontStyle]::Bold)
$valHash = New-Row 'Hashrate'  34
$valGpu  = New-Row 'GPU'       58
$valBal  = New-Row 'Balance'   82
$valEst  = New-Row 'Est. blk/day' 106

$lblMode = New-Object System.Windows.Forms.Label
$lblMode.SetBounds(20,196,50,24); $lblMode.Text='Mode:'; $lblMode.ForeColor=[System.Drawing.Color]::White
$form.Controls.Add($lblMode)
$cmbMode = New-Object System.Windows.Forms.ComboBox
$cmbMode.SetBounds(72,194,372,24); $cmbMode.DropDownStyle='DropDownList'
$cmbMode.BackColor=$cPanel; $cmbMode.ForeColor=[System.Drawing.Color]::White
$cmbMode.Items.AddRange(@(
    'SOLO - luckypool (full block reward, high variance)',
    'POOL - luckypool (steady, 1% fee, 2h payouts)',
    'POOL - minebtx (community pool, dexbtx miner)')) | Out-Null
$idx0 = 0; if (Test-Path $MODE_FILE) { try { $idx0=[int](Get-Content $MODE_FILE -First 1) } catch {} }
if ($idx0 -lt 0 -or $idx0 -gt 2) { $idx0 = 0 }
$cmbMode.SelectedIndex = $idx0
$form.Controls.Add($cmbMode)

$lblAddr = New-Object System.Windows.Forms.Label
$lblAddr.SetBounds(20,228,50,22); $lblAddr.Text='Payout:'; $lblAddr.ForeColor=[System.Drawing.Color]::White
$form.Controls.Add($lblAddr)
$txtAddr = New-Object System.Windows.Forms.TextBox
$txtAddr.SetBounds(72,226,372,22); $txtAddr.BackColor=$cPanel; $txtAddr.ForeColor=$cAccent
$txtAddr.BorderStyle='FixedSingle'; $txtAddr.Font=New-Object System.Drawing.Font('Consolas',8)
$txtAddr.Text = $script:PayoutAddr
$form.Controls.Add($txtAddr)

function New-Btn { param($Text,$X,$W,$Back,$Fore)
    $b=New-Object System.Windows.Forms.Button; $b.SetBounds($X,258,$W,52); $b.Text=$Text
    $b.FlatStyle='Flat'; $b.FlatAppearance.BorderSize=0; $b.BackColor=$Back; $b.ForeColor=$Fore
    $b.Font=New-Object System.Drawing.Font('Segoe UI',11,[System.Drawing.FontStyle]::Bold); $b.Cursor='Hand'
    $form.Controls.Add($b); return $b
}
$btnStart = New-Btn 'START' 26 205 $cAccent ([System.Drawing.Color]::Black)
$btnStop  = New-Btn 'STOP'  247 197 $cRed ([System.Drawing.Color]::White)

$lblAction = New-Object System.Windows.Forms.Label
$lblAction.SetBounds(16,316,438,40); $lblAction.TextAlign='MiddleCenter'; $lblAction.ForeColor=$cGray
$form.Controls.Add($lblAction)

$applyStatus = {
    param($s)
    if (-not $s.Wsl)        { $lblStatus.Text='WSL OFF'; $lblStatus.ForeColor=$cRed }
    elseif ($s.Mining)      { $lblStatus.Text='MINING';  $lblStatus.ForeColor=$cAccent }
    else                    { $lblStatus.Text='STOPPED'; $lblStatus.ForeColor=$cYellow }
    $valAct.Text=$s.Phase
    $valAct.ForeColor = if ($s.Phase -match '\[!\]') {$cRed} elseif ($s.Mining) {$cAccent} else {$cYellow}
    $valHash.Text=$s.Hashrate; $valGpu.Text=$s.Gpu
    $valEst.Text = if ($s.EstDay -gt 0) {('{0:N3}  (~1 block per {1:N1} days)' -f $s.EstDay,(1/$s.EstDay))} else {'-'}
}
$refresh = { & $applyStatus (Get-Status) }

$slowBlock = {
    param($addr)
    $bal='-'; $net=''
    if ($addr) {
        try { $r=Invoke-RestMethod -Uri ("https://explorer.minebtx.com/api/address/$addr") -TimeoutSec 6
              $c=$r.chain_stats; $bal=('{0:N4} BTX' -f (([int64]$c.funded_txo_sum-[int64]$c.spent_txo_sum)/1e8) ) } catch {}
    }
    try { $ls=Invoke-RestMethod -Uri 'https://btx.luckypool.io/api/stats' -TimeoutSec 8
          if ($ls.network.hashrate) { $net=[string][double]$ls.network.hashrate } } catch {}
    "$bal|||$net"
}
$script:slowJob=$null
$kickSlow = { if (-not $script:slowJob) { $script:slowJob = Start-Job -ScriptBlock $slowBlock -ArgumentList $script:PayoutAddr } }
$reapSlow = {
    if ($script:slowJob -and $script:slowJob.State -ne 'Running') {
        $res = Receive-Job $script:slowJob; Remove-Job $script:slowJob -Force; $script:slowJob=$null
        if ($res) { $pp=$res -split '\|\|\|',2; if($pp[0]){$valBal.Text=$pp[0]}; if($pp.Count -gt 1 -and $pp[1]){ try{$script:luckyNet=[double]$pp[1]}catch{} } }
    }
}

$btnStart.Add_Click({
    $addr=$txtAddr.Text.Trim()
    if ($addr -notmatch '^btx1[a-z0-9]{20,90}$') {
        $lblAction.Text='Enter YOUR btx1... payout address first.'; $txtAddr.ForeColor=$cRed; return
    }
    $txtAddr.ForeColor=$cAccent
    $idx=[math]::Max(0,$cmbMode.SelectedIndex)
    $btnStart.Enabled=$false; $btnStop.Enabled=$false
    $lblAction.Text='Starting...'; $form.Refresh()
    & wsl.exe -e true 2>$null | Out-Null
    Set-PayoutAddr $addr
    Set-Content -Path $MODE_FILE -Value $idx
    $out = Start-Mode $idx
    $lblAction.Text = ("$out".Trim() -split "`n")[-1]
    $btnStart.Enabled=$true; $btnStop.Enabled=$true
    & $refresh
})
$btnStop.Add_Click({
    $btnStart.Enabled=$false; $btnStop.Enabled=$false
    $lblAction.Text='Stopping miners...'; $form.Refresh()
    Stop-All
    $lblAction.Text='Stopped. (WSL stays up; run "wsl --shutdown" to also free its RAM.)'
    $btnStart.Enabled=$true; $btnStop.Enabled=$true
    & $refresh
})

$script:lastSlow=0
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval=6000
$timer.Add_Tick({
    try {
        & $refresh
        & $reapSlow
        if ((NowMs) - $script:lastSlow -gt 30000) { $script:lastSlow = NowMs; & $kickSlow }
    } catch {
        Add-Content -Path $GUI_LOG -Value "[$(Get-Date -Format 'HH:mm:ss')] TICK ERROR: $($_.Exception.Message)" -ErrorAction SilentlyContinue
    }
})
$timer.Start()
& $refresh
& $kickSlow
$form.Add_Shown({ $form.Activate() })
[System.Windows.Forms.Application]::Run($form)
