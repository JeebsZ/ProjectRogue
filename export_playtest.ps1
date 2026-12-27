# One-Click Playtest Export Script for Trinket Roguelike (Windows x64)
# Usage: Right-click -> Run with PowerShell, OR run `.\export_playtest.ps1` in terminal.

param(
    [string]$GodotExe = "C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64_console.exe",
    [string]$VersionTag = "Playtest"
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$OutDir = Join-Path $ProjectDir "exports\TrinketRoguelike_Test"
$ExePath = Join-Path $OutDir "TrinketRoguelike.exe"
$ZipPath = Join-Path $ProjectDir "exports\TrinketRoguelike_$VersionTag.zip"

if (-not (Test-Path $GodotExe)) {
    Write-Error "Godot console executable not found at: $GodotExe"
    exit 1
}

if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

Write-Host "Exporting Windows Desktop build..." -ForegroundColor Cyan
& $GodotExe --headless --path $ProjectDir --export-release "Windows Desktop" $ExePath
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $ExePath)) {
    Write-Error "Godot export failed with exit code $LASTEXITCODE"
    exit 1
}

if (Test-Path $ZipPath) { Remove-Item -Force $ZipPath }
Write-Host "Zipping playtest build -> $ZipPath" -ForegroundColor Cyan
Compress-Archive -Path "$OutDir\*" -DestinationPath $ZipPath -Force

$SizeMB = [math]::Round((Get-Item $ZipPath).Length / 1MB, 2)
Write-Host "DONE! Ready to share: $ZipPath ($SizeMB MB)" -ForegroundColor Green
