param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$GodotDir = "E:\Setups\Godot_v4.8-stable_win64.exe",
    [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"

$GodotConsole = Join-Path $GodotDir "Godot_v4.8-stable_win64_console.exe"
$GodotGui = Join-Path $GodotDir "Godot_v4.8-stable_win64.exe"
if (-not (Test-Path $GodotConsole) -or -not (Test-Path $GodotGui)) {
    throw "Godot 4.8 binaries not found in $GodotDir"
}

if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Join-Path $ProjectRoot "build\lan_bundle"
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$PckPath = Join-Path $OutDir "WordSparkESL.pck"
Write-Host "Exporting WordSparkESL.pck to $PckPath ..."
& $GodotConsole --headless --path $ProjectRoot --export-pack "Windows Desktop" $PckPath
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $PckPath)) {
    throw "Failed to export WordSparkESL.pck (exit code $LASTEXITCODE)"
}

$GuiDest = Join-Path $OutDir "Godot_v4.8-stable_win64.exe"
Copy-Item -Force $GodotGui $GuiDest

$BatPath = Join-Path $OutDir "Play_WordSparkESL.bat"
@"
@echo off
start "" "%~dp0Godot_v4.8-stable_win64.exe" --main-pack "%~dp0WordSparkESL.pck"
"@ | Set-Content -Encoding ASCII $BatPath

$LanIps = @()
try {
    $LanIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } |
        Select-Object -ExpandProperty IPAddress -Unique)
} catch {}
$SampleIp = if ($LanIps.Count -gt 0) { $LanIps[0] } else { "<YOUR_PC1_LAN_IP>" }

$ReadmePath = Join-Path $OutDir "README_LAN_TEST.txt"
@"
WordSpark ESL - Windows LAN Test Bundle
=======================================

1. Copy this entire 'lan_bundle' folder to Windows PC #2 (USB or shared folder).
2. Double-click Play_WordSparkESL.bat on PC #2.

Multiplayer Option A: Local Wi-Fi Relay Server (6-character room code)
----------------------------------------------------------------------
On PC #1 (dev machine), start the Python relay server:
  uv run --directory E:\proj\vocab_game\server python server.py

Allow TCP port 8765 through Windows Defender Firewall on PC #1 (Private Wi-Fi),
then on BOTH PC #1 and PC #2 (or PC #2 in Join Room), enter Relay URL:
  ws://${SampleIp}:8765
(The game remembers the Relay URL after you enter/connect to it.)

Multiplayer Option B: Direct LAN (ENet, no Python server required)
------------------------------------------------------------------
1. On PC #1 and PC #2, switch Transport dropdown to "LAN / Local (ENet)".
2. On PC #1, select "Host Match" (allow UDP port 7000 in Windows Firewall).
3. On PC #2, select "Join Room" and enter the Host's room code or ${SampleIp}:7000.
"@ | Set-Content -Encoding UTF8 $ReadmePath

$PckSizeMb = [math]::Round((Get-Item $PckPath).Length / 1MB, 2)
Write-Host "Bundle ready in: $OutDir"
Write-Host "  WordSparkESL.pck ($PckSizeMb MB)"
Write-Host "  Godot_v4.8-stable_win64.exe"
Write-Host "  Play_WordSparkESL.bat"
Write-Host "  README_LAN_TEST.txt (detected LAN IP: $SampleIp)"
