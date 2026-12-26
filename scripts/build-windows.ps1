$ErrorActionPreference = "Stop"

Write-Host "=== Building OpenWASD for Windows ===" -ForegroundColor Cyan

# 1. Build Rust remapping engine
Push-Location "$PSScriptRoot\..\engine"
cargo build --release
Pop-Location

# 2. Build Flutter Windows desktop app
Push-Location "$PSScriptRoot\..\app"
flutter pub get
flutter build windows --release
Pop-Location

# 3. Bundle openwasd-engine.exe next to the Flutter executable
$ReleaseDir = "$PSScriptRoot\..\app\build\windows\x64\runner\Release"
$EngineExe  = "$PSScriptRoot\..\engine\target\release\openwasd-engine.exe"
Copy-Item -Force $EngineExe "$ReleaseDir\openwasd-engine.exe"

Write-Host ""
Write-Host "Build complete! Portable Windows bundle is ready at:" -ForegroundColor Green
Write-Host "  $ReleaseDir" -ForegroundColor Yellow
Write-Host ""
Write-Host "Reminder for Virtual Xbox 360 / DualShock 4 emulation on Windows:" -ForegroundColor Cyan
Write-Host "  1. Install ViGEmBus (free, open-source): https://github.com/nefarius/ViGEmBus/releases/latest"
Write-Host "  2. (Recommended) Install HidHide to prevent double input: https://github.com/nefarius/HidHide/releases/latest"
