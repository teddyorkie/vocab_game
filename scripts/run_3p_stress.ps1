<#
.SYNOPSIS
Launch local relay_server.py and run both the Python 3-player relay stress test
and the Godot 25-match (125-round) multi-game soak + zero-leak test suite.
#>
$ErrorActionPreference = "Stop"

$repo = Split-Path -Parent $PSScriptRoot
$godot = "E:\Setups\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"

Write-Host "1/5 Running Python 3-player 25-match relay stress test..." -ForegroundColor Cyan
uv run --project "$repo\server" python "$repo\server\test_relay_stress.py"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "2/5 Validating Godot project integrity..." -ForegroundColor Cyan
uv run python "$repo\.agents\skills\godot-nodes-scenes\scripts\check_godot_project.py" $repo --json
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "3/5 Compiling all GDScript files..." -ForegroundColor Cyan
& $godot --headless --path $repo --script res://tests/check_scripts_compile.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "4/5 Running unit tests + zero-leak check..." -ForegroundColor Cyan
& $godot --headless --path $repo --script res://tests/test_runner.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "5/5 Running 25-match all-game 3-player Godot soak test..." -ForegroundColor Cyan
& $godot --headless --path $repo --script res://tests/test_mp_stress.gd
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "ALL 3-PLAYER STRESS & LEAK CHECKS PASSED!" -ForegroundColor Green
