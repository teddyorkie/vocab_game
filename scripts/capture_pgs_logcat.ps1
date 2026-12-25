<#
.SYNOPSIS
    Capture Android logcat diagnostics for Google Play Games Services sign-in.
.DESCRIPTION
    Finds adb.exe, clears stale logcat buffer, streams filtered GPGS / OAuth tags
    to console and .tmp\pgs_logcat.txt while you reproduce Sign In -> Continue.
#>
param(
    [int]$TimeoutSeconds = 45,
    [string]$OutFile = ".tmp\pgs_logcat.txt"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$adb = Get-Command adb -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1
if (-not $adb) {
    $candidates = @(
        "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
        "C:\Android\platform-tools\adb.exe",
        "$env:USERPROFILE\platform-tools\adb.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) {
            $adb = $c
            break
        }
    }
}

if (-not $adb) {
    Write-Error "adb.exe was not found on PATH or standard SDK locations. Install Android SDK Platform-Tools and ensure USB Debugging is enabled on your phone."
    exit 1
}

$devices = & $adb devices
Write-Host ($devices -join "`n")
if (-not ($devices | Where-Object { $_ -match "\tdevice$" })) {
    Write-Error "No authorized Android device detected. Connect USB cable, enable USB Debugging, and accept the RSA prompt on your phone."
    exit 1
}

$outDir = Split-Path -Parent $OutFile
if ($outDir -and -not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

& $adb logcat -c
Write-Host "Cleared logcat. On your phone, open WordSpark ESL -> Settings -> tap Sign In -> tap Continue."
Write-Host "Capturing GPGS/OAuth logs for $TimeoutSeconds seconds -> $OutFile"

$tags = @(
    "SignInProxy:V",
    "GodotPlayGameServices:V",
    "godot:V",
    "GamesServiceBroker:V",
    "SignInAuthenticator:V",
    "Auth:V",
    "GooglePlayServicesUtil:V",
    "AndroidRuntime:E",
    "*:S"
)

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $adb
$psi.Arguments = "logcat -v threadtime " + ($tags -join " ")
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true

$proc = [System.Diagnostics.Process]::Start($psi)
$lines = New-Object System.Collections.Generic.List[string]
$sw = [System.Diagnostics.Stopwatch]::StartNew()

try {
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSeconds -and -not $proc.HasExited) {
        while (-not $proc.StandardOutput.EndOfStream) {
            $line = $proc.StandardOutput.ReadLine()
            if ($null -ne $line) {
                $lines.Add($line)
                Write-Host $line
            }
            if ($sw.Elapsed.TotalSeconds -ge $TimeoutSeconds) { break }
        }
        Start-Sleep -Milliseconds 150
    }
} finally {
    if (-not $proc.HasExited) {
        $proc.Kill()
    }
    $lines | Set-Content -Path $OutFile -Encoding UTF8
    Write-Host "`nSaved $($lines.Count) lines -> $OutFile"
}
