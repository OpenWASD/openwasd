param(
    [switch]$SkipInstaller
)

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
Write-Host "Portable Windows bundle ready at:" -ForegroundColor Green
Write-Host "  $ReleaseDir" -ForegroundColor Yellow

# 4. Build standalone Windows installer (OpenWASD-Setup-x64.exe) if Inno Setup 6 is installed
if (-not $SkipInstaller) {
    $isccCandidates = @(
        "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
        "C:\Program Files\Inno Setup 6\ISCC.exe",
        (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe")
    )
    $iscc = $isccCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

    if ($iscc) {
        Write-Host ""
        Write-Host "=== Compiling Windows Installer (OpenWASD-Setup-x64.exe) ===" -ForegroundColor Cyan
        & $iscc "$PSScriptRoot\openwasd-installer.iss"
        if ($LASTEXITCODE -ne 0) {
            throw "Inno Setup compilation failed with exit code $LASTEXITCODE"
        }
        $SetupExe = Resolve-Path "$PSScriptRoot\..\OpenWASD-Setup-x64.exe"
        Write-Host ""
        Write-Host "Windows executable installer ready at:" -ForegroundColor Green
        Write-Host "  $SetupExe" -ForegroundColor Yellow
    } else {
        Write-Host ""
        Write-Host "Inno Setup 6 not found — skipped OpenWASD-Setup-x64.exe." -ForegroundColor Yellow
        Write-Host "Install Inno Setup 6 to build the .exe installer locally:" -ForegroundColor Cyan
        Write-Host "  winget install JRSoftware.InnoSetup"
    }
}
