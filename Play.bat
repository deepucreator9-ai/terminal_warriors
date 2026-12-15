@echo off
where pwsh >nul 2>&1
if errorlevel 1 (
    echo PowerShell 7 ^(pwsh^) is required. Install it via: winget install Microsoft.PowerShell
    pause
    exit /b 1
)
where wt >nul 2>&1
if not errorlevel 1 (
    wt -M pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Game.ps1"
) else (
    pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Game.ps1"
)