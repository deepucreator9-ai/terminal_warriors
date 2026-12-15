#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'Engine\Renderer.ps1')
. (Join-Path $PSScriptRoot 'Engine\Input.ps1')
. (Join-Path $PSScriptRoot 'Engine\Audio.ps1')
. (Join-Path $PSScriptRoot 'Engine\SaveManager.ps1')
. (Join-Path $PSScriptRoot 'Game\Weapons.ps1')
. (Join-Path $PSScriptRoot 'Game\DungeonGen.ps1')
. (Join-Path $PSScriptRoot 'Game\DungeonEngine.ps1')

$Warriors = @(
    [PSCustomObject]@{ Name = 'STRIKER';  WeaponId = 'pulse';   MaxHP = 12; Speed = 24.0; DashCD = 1.05; Desc = 'Balanced cyber-runner  // Pulse Blaster' }
    [PSCustomObject]@{ Name = 'BREACHER'; WeaponId = 'shotgun'; MaxHP = 16; Speed = 20.5; DashCD = 1.35; Desc = 'Heavy shock-trooper    // Scatter Bus Shotgun' }
    [PSCustomObject]@{ Name = 'GHOST';    WeaponId = 'smg';     MaxHP = 8;  Speed = 28.5; DashCD = 0.70; Desc = 'Glass-cannon sprinter  // Twin-Thread SMG' }
)

function Wait-TerminalSize {
    while (-not (Test-TerminalSize)) {
        [Console]::Clear()
        Write-Host "TERMINAL WARRIORS requires at least 96x30 characters." -ForegroundColor Yellow
        Write-Host "Current: $([Console]::WindowWidth)x$([Console]::WindowHeight). Maximize Windows Terminal, then press any key (Q to quit)." -ForegroundColor Cyan
        $k = [Console]::ReadKey($true)
        if ($k.Key -eq 'Q') { return $false }
    }
    return $true
}

function Show-TitleScreen {
    $save = Get-SaveData
    $sel = 0
    $tick = 0
    Clear-InputQueue

    $logo = @(
        " ╔╦╗╔═╗╦═╗╔╦╗╦╔╗╔╔═╗╦    ╦ ╦╔═╗╦═╗╦═╗╦╔═╗╦═╗╔═╗"
        "  ║ ║╣ ╠╦╝║║║║║║║╠═╣║    ║║║╠═╣╠╦╝╠╦╝║║ ║╠╦╝╚═╗"
        "  ╩ ╚═╝╩╚═╩ ╩╩╝╚╝╩ ╩╩═╝  ╚╩╝╩ ╩╩╚═╩╚═╩╚═╝╩╚═╚═╝"
    )

    while ($true) {
        Clear-Frame
        Draw-Box 0 0 96 30 "TWIN-STICK DUNGEON CRAWLER // v1.0" $script:C.Border $script:C.Cyan

        $lCol = if (($tick / 10) % 2 -lt 1) { $script:C.Cyan } else { $script:C.BorderHi }
        for ($i = 0; $i -lt $logo.Count; $i++) { Draw-Text 23 (2 + $i) $logo[$i] $lCol }
        Draw-Text 17 6 "WASD: Move  |  ARROWS: Shoot  |  SPACE: Dodge-Roll  |  E: Loot/Shop" $script:C.Yellow

        # Career Records Strip
        $rec = "HIGH SCORE: $($save.HighScore)   |   BEST FLOOR: 0x0$($save.BestFloor)   |   TOTAL KILLS: $($save.TotalKills)"
        Draw-Text ([int](48 - $rec.Length / 2)) 8 $rec $script:C.Green

        Draw-Text 10 10 "CHOOSE YOUR WARRIOR:" $script:C.White
        for ($i = 0; $i -lt $Warriors.Count; $i++) {
            $w = $Warriors[$i]
            $y = 12 + $i * 4
            $isSel = ($i -eq $sel)
            $bCol = if ($isSel) { $script:C.Yellow } else { $script:C.Dim }
            $pre  = if ($isSel) { ">> " } else { "   " }
            Draw-Box 10 $y 76 4 "$pre$($w.Name)" $bCol $bCol
            Draw-Text 13 ($y + 1) $w.Desc $script:C.White
            Draw-Text 13 ($y + 2) "HP: $($w.MaxHP)   SPEED: $([int]$w.Speed)   DASH CD: $($w.DashCD)s" $script:C.Cyan
        }

        $pCol = if (($tick / 8) % 2 -lt 1) { $script:C.Green } else { $script:C.White }
        Draw-Text 23 26 "[UP/DOWN] Select   [ENTER / SPACE] Press Start   [Q] Quit" $pCol
        Flush-Frame

        $k = Get-MenuKey
        switch ($k) {
            'Up'    { $sel = ($sel - 1 + $Warriors.Count) % $Warriors.Count; Play-Sfx 'Move' }
            'Down'  { $sel = ($sel + 1) % $Warriors.Count; Play-Sfx 'Move' }
            { $_ -in @('Enter', 'Space') } { Play-Sfx 'Select'; return $Warriors[$sel] }
            'Q'     { return $null }
            'Escape'{ return $null }
        }
        $tick++
        Start-Sleep -Milliseconds 35
    }
}

function Show-GameOverScreen {
    param($State, $Save)
    Play-Sfx 'GameOver'
    Clear-InputQueue
    Start-Sleep -Milliseconds 150

    while ($true) {
        Clear-Frame
        Draw-Box 14 5 68 20 "CONNECTION TERMINATED // GAME OVER" $script:C.Red $script:C.Red
        Draw-Text 20 8  "Warrior Class    : $($State.Player.ClassName)" $script:C.White
        Draw-Text 20 10 "Sector Reached   : 0x0$($State.Dungeon.Floor)  (Best: 0x0$($Save.BestFloor))" $script:C.Cyan
        Draw-Text 20 12 "Hostiles Purged  : $($State.Kills)" $script:C.White
        Draw-Text 20 14 "Run Score        : $($State.Score)" $script:C.Yellow
        Draw-Text 20 16 "All-Time Best    : $($Save.HighScore)" $script:C.Green
        Draw-Text 20 18 "Weapon Loadout   : $(($State.Player.Weapons | ForEach-Object { $_.Name }) -join ' + ')" $script:C.Magenta
        Draw-Text 21 22 "[R / ENTER] Play Again        [Q / ESC] Exit" $script:C.White
        Flush-Frame

        $k = Get-MenuKey
        if ($k -in @('R', 'Enter', 'Space')) { return $true }
        if ($k -in @('Q', 'Escape')) { return $false }
        Start-Sleep -Milliseconds 35
    }
}

try { $Host.UI.RawUI.WindowTitle = "TERMINAL WARRIORS // Twin-Stick" } catch {}
if (-not (Wait-TerminalSize)) { return }

try {
    Enter-TerminalMode
    Initialize-Audio

    while ($true) {
        $warrior = Show-TitleScreen
        if ($null -eq $warrior) { break }

        $result = Start-DungeonRun $warrior
        if ($result.Status -eq 'Quit') { break }

        $save = Update-SaveData $result.Score $result.Dungeon.Floor $result.Kills
        $again = Show-GameOverScreen $result $save
        if (-not $again) { break }
    }
} finally {
    Stop-Audio
    Exit-TerminalMode
}