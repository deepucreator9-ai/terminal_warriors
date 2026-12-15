$ErrorActionPreference = 'Stop'

$Repo       = "deepucreator9-ai/terminal_warriors"
$ZipName    = "TerminalWarriors-v1.0.0.zip"
$ZipUrl     = "https://github.com/$Repo/releases/latest/download/$ZipName"
$InstallDir = Join-Path $HOME "terminal_warriors"
$TempZip    = Join-Path $env:TEMP $ZipName

if ($env:OS -ne 'Windows_NT') {
    Write-Host "Terminal Warriors requires Windows (uses Win32 real-time input)." -ForegroundColor Red
    return
}

try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

Write-Host "Downloading Terminal Warriors..." -ForegroundColor Cyan
Invoke-WebRequest -Uri $ZipUrl -OutFile $TempZip -UseBasicParsing

New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
Expand-Archive -Path $TempZip -DestinationPath $InstallDir -Force
Remove-Item $TempZip -Force -ErrorAction SilentlyContinue
Get-ChildItem -Path $InstallDir -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

$Entry = Join-Path $InstallDir "Start-Game.ps1"
Write-Host "Installed to: $InstallDir" -ForegroundColor Green

if ($PSVersionTable.PSVersion.Major -ge 7) {
    Write-Host "Launching Terminal Warriors..." -ForegroundColor Cyan
    & $Entry
} elseif (Get-Command pwsh -ErrorAction SilentlyContinue) {
    Write-Host "Launching with PowerShell 7..." -ForegroundColor Cyan
    pwsh -NoProfile -ExecutionPolicy Bypass -File $Entry
} else {
    Write-Host "PowerShell 7 (pwsh) is required to run Terminal Warriors." -ForegroundColor Yellow
    Write-Host "Install it with: winget install Microsoft.PowerShell" -ForegroundColor Cyan
    Write-Host "Then run: pwsh `"$Entry`"" -ForegroundColor Cyan
}