#Requires -Version 5.1
param(
    [ValidateSet("Service", "Portable")]
    [string]$Mode = "Service",

    [string]$Version = "0.31.6",
    [int]$Port = 9182
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$ToolsDir = Join-Path $Root "tools"
$BaseName = "windows_exporter-$Version-amd64"
$ListenAddress = ":$Port"

New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null

function Test-ExporterUp {
    try {
        $r = Invoke-WebRequest -Uri "http://localhost:$Port/metrics" -UseBasicParsing -TimeoutSec 3
        return $r.StatusCode -eq 200
    } catch {
        return $false
    }
}

function Install-ServiceMode {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
    if (-not $isAdmin) {
        Write-Error "Service mode requires Administrator. Use: .\install-windows-exporter.ps1 -Mode Portable"
    }

    $msiUrl = "https://github.com/prometheus-community/windows_exporter/releases/download/v$Version/$BaseName.msi"
    $msiPath = Join-Path $ToolsDir "$BaseName.msi"

    Write-Host "Downloading $msiUrl ..."
    Invoke-WebRequest -Uri $msiUrl -OutFile $msiPath -UseBasicParsing

    Write-Host "Installing windows_exporter on port $Port ..."
    $args = @(
        "/i", $msiPath,
        "/qn",
        "ADDLOCAL=FirewallException",
        "LISTEN_PORT=$Port"
    )
    $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList $args -Wait -PassThru
    if ($proc.ExitCode -ne 0) {
        throw "msiexec failed with exit code $($proc.ExitCode)"
    }

    Start-Sleep -Seconds 3
    if (-not (Test-ExporterUp)) {
        throw "Service installed but http://localhost:$Port/metrics is not responding"
    }

    Write-Host "OK: windows_exporter Windows service is running on port $Port"
}

function Install-PortableMode {
    $exeUrl = "https://github.com/prometheus-community/windows_exporter/releases/download/v$Version/$BaseName.exe"
    $exePath = Join-Path $ToolsDir "$BaseName.exe"

    if (-not (Test-Path $exePath)) {
        Write-Host "Downloading $exeUrl ..."
        Invoke-WebRequest -Uri $exeUrl -OutFile $exePath -UseBasicParsing
    }

    $existing = Get-Process -Name "windows_exporter" -ErrorAction SilentlyContinue
    if ($existing) {
        Write-Host "windows_exporter already running (PID $($existing.Id))"
    } else {
        Write-Host "Starting windows_exporter on $ListenAddress ..."
        Start-Process -FilePath $exePath -ArgumentList "--web.listen-address=$ListenAddress" -WindowStyle Hidden
        Start-Sleep -Seconds 2
    }

    if (-not (Test-ExporterUp)) {
        throw "Failed to reach http://localhost:$Port/metrics"
    }

    Write-Host "OK: windows_exporter portable mode on http://localhost:$Port/metrics"
    Write-Host "Note: process stops after reboot. Use -Mode Service for persistence."
}

Write-Host "=== windows_exporter v$Version port $Port ==="

if (Test-ExporterUp) {
    Write-Host "windows_exporter already responds at http://localhost:$Port/metrics"
    exit 0
}

switch ($Mode) {
    "Service" { Install-ServiceMode }
    "Portable" { Install-PortableMode }
}

Write-Host ""
Write-Host "Metrics:  curl.exe http://localhost:$Port/metrics"
Write-Host "Prometheus target: host.docker.internal:$Port (job: windows)"
Write-Host "Reload Prometheus:"
Write-Host "  curl.exe -X POST http://localhost:9189/-/reload"
