$ErrorActionPreference = "SilentlyContinue"

# Check if ViGEmBus driver is already installed
$vigemDriver = Get-CimInstance Win32_SystemDriver | Where-Object { $_.Name -match "ViGEmBus" }
if ($vigemDriver) {
    Write-Host "ViGEmBus driver is already installed."
    exit 0
}

$url = "https://github.com/nefarius/ViGEmBus/releases/download/v1.22.0/ViGEmBus_1.22.0_x64_x86_arm64.exe"
$installerPath = Join-Path $env:TEMP "ViGEmBus_1.22.0_x64_x86_arm64.exe"

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Write-Host "Downloading official ViGEmBus virtual controller driver..."
    Invoke-WebRequest -Uri $url -OutFile $installerPath -UseBasicParsing -TimeoutSec 45
    if (Test-Path $installerPath) {
        Start-Process -FilePath $installerPath -ArgumentList "/passive", "/norestart" -Wait
    }
} catch {
    Write-Host "Skipped automatic ViGEmBus download: $_"
}
exit 0
