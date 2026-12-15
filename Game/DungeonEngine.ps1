$script:Rng = [System.Random]::new()

function Test-SolidTile {
    param($Room, [double]$X, [double]$Y)
    $ix = [int][Math]::Round($X)
    $iy = [int][Math]::Round($Y)
    if ($ix -le 0 -or $ix -ge ($script:ArenaW - 1) -or $iy -le 0 -or $iy -ge ($script:ArenaH - 1)) { return $true }
    $t = $Room.Tiles[$ix, $iy]
    return ($t -eq '#' -or $t -eq '=')
}

function Spawn-PlayerShots {
    param($State, [double]$DX, [double]$DY)
    $p = $State.Player
    $w = $p.Weapons[$p.ActiveSlot]
    $p.FireCD = $w.Cooldown
    Play-Sfx $w.Sfx

    $baseAngle = [Math]::Atan2($DY, $DX)
    for ($i = 0; $i -lt $w.Pellets; $i++) {
        $offset = 0.0
        if ($w.Pellets -gt 1) {
            $offset = ($i - ($w.Pellets - 1) / 2.0) * $w.Spread
        } elseif ($w.Spread -gt 0) {
            $offset = ($script:Rng.NextDouble() * 2.0 - 1.0) * $w.Spread
        }
        $ang = $baseAngle + $offset
        $vx = [Math]::Cos($ang) * $w.Speed
        $vy = [Math]::Sin($ang) * $w.Speed * 0.58   # Aspect-ratio compensation
        $State.Bullets.Add([PSCustomObject]@{
            X = $p.X + $DX * 1.1; Y = $p.Y + $DY * 0.8
            VX = $vx; VY = $vy; FromPlayer = $true
            Damage = $w.Damage + $p.BonusDmg
            Pierce = $w.Pierce; Bounces = $w.Bounces; Explosive = $w.Explosive
            Char = $w.Char; Color = $script:C[$w.ColorKey]
            Life = 1.8; HitIds = [System.Collections.Generic.List[int]]::new()
        })
    }
    Add-Particle ($p.X + $DX * 1.2) ($p.Y + $DY * 0.8) '+' $script:C.White 3 0.0
}

function Spawn-EnemyBullet {
    param($State, [double]$X, [double]$Y, [double]$Angle, [double]$Speed = 21.0, [string]$Char = '*', [string]$Color = $script:C.Magenta)
    $State.Bullets.Add([PSCustomObject]@{
        X = $X; Y = $Y
        VX = [Math]::Cos($Angle) * $Speed
        VY = [Math]::Sin($Angle) * $Speed * 0.58
        FromPlayer = $false; Damage = 1
        Pierce = $false; Bounces = 0; Explosive = $false
        Char = $Char; Color = $Color; Life = 3.2; HitIds = $null
    })
}

function Damage-Enemy {
    param($State, $Room, $Enemy, [int]$Amount)
    if ($Enemy.HP -le 0) { return }
    $Enemy.HP -= $Amount
    $Enemy.HitFlash = 3
    Add-Particle $Enemy.X ($Enemy.Y - 0.8) "-$Amount" $script:C.Yellow 9 -0.22
    if ($Enemy.HP -le 0) {
        $State.Score += $Enemy.Score
        $State.Kills++
        if ($Enemy.IsBoss) {
            Play-Sfx 'Explode'; Add-ScreenShake 10; Add-ScreenFlash 2
            for ($k = 0; $k -lt 10; $k++) {
                $px = $Enemy.X + ($script:Rng.NextDouble() * 6 - 3)
                $py = $Enemy.Y + ($script:Rng.NextDouble() * 4 - 2)
                Add-Particle $px $py '*' $script:C.Orange 14 -0.1
            }
            for ($b = 0; $b -lt 6; $b++) {
                $Room.Pickups.Add([PSCustomObject]@{ X = $Enemy.X + ($script:Rng.NextDouble()*4 - 2); Y = $Enemy.Y + ($script:Rng.NextDouble()*2 - 1); Kind = 'Bit'; Value = 5 })
            }
            $Room.Pickups.Add([PSCustomObject]@{ X = $Enemy.X; Y = $Enemy.Y + 2; Kind = 'Heart'; Value = 4 })
        } else {
            Play-Sfx 'Kill'; Add-ScreenShake 2
            Add-Particle $Enemy.X $Enemy.Y 'X' $script:C.Orange 7 0.0
            # Split-Worm death burst
            if ($Enemy.Kind -eq 'worm') {
                for ($a = 0; $a -lt 4; $a++) {
                    Spawn-EnemyBullet $State $Enemy.X $Enemy.Y ($a * [Math]::PI / 2.0) 18.0 'o' $script:C.Magenta
                }
            }
            # Drops
            $roll = $script:Rng.Next(0, 100)
            if ($roll -lt 65) {
                $Room.Pickups.Add([PSCustomObject]@{ X = $Enemy.X; Y = $Enemy.Y; Kind = 'Bit'; Value = (2 + $State.Dungeon.Floor) })
            } elseif ($roll -lt 78) {
                $Room.Pickups.Add([PSCustomObject]@{ X = $Enemy.X; Y = $Enemy.Y; Kind = 'Heart'; Value = 2 })
            }
        }
    } else {
        Play-Sfx 'Hit'
    }
}

function Trigger-Explosion {
    param($State, $Room, [double]$EX, [double]$EY, [int]$Damage)
    Play-Sfx 'Explode'; Add-ScreenShake 5
    foreach ($off in @(@(0,0), @(-2,0), @(2,0), @(0,-1), @(0,1), @(-1,-1), @(1,1), @(-1,1), @(1,-1))) {
        Add-Particle ($EX + $off[0]) ($EY + $off[1]) '*' $script:C.Orange 8 0.0
    }
    foreach ($e in $Room.Enemies) {
        if ($e.HP -le 0) { continue }
        $dx = ($e.X - $EX) / 1.7
        $dy = $e.Y - $EY
        if (($dx * $dx + $dy * $dy) -le 11.0) {
            Damage-Enemy $State $Room $e $Damage
        }
    }
}

function Hurt-Player {
    param($State, [int]$Amount)
    $p = $State.Player
    if ($p.InvulnTimer -gt 0 -or $p.DashTimer -gt 0) { return }
    $p.HP = [Math]::Max(0, $p.HP - $Amount)
    $p.InvulnTimer = 0.85
    Play-Sfx 'Hurt'; Add-ScreenShake 6; Add-ScreenFlash 2
    Add-Particle $p.X ($p.Y - 1) "-$Amount HP" $script:C.Red 14 -0.2
    if ($p.HP -le 0) { $State.Status = 'GameOver' }
}

function Enter-Room {
    param($State, [int]$RX, [int]$RY, [double]$SpawnX, [double]$SpawnY)
    $State.Dungeon.CurKey = "$RX,$RY"
    $room = $State.Dungeon.Rooms[$State.Dungeon.CurKey]
    $room.Visited = $true
    $State.Player.X = $SpawnX
    $State.Player.Y = $SpawnY
    $State.Player.InvulnTimer = 0.45
    $State.Bullets.Clear()
    $State.Trails.Clear()
    Clear-Particles
    if ($room.Type -eq 'BOSS' -and -not $room.Cleared) {
        Play-Sfx 'BossRoar'; Add-ScreenShake 6
        $State.Toast = "WARNING: $($room.Enemies[0].Name) ENGAGED!"
        $State.ToastTimer = 3.0
    } elseif ($room.Type -eq 'TREASURE' -and -not $room.Pedestals[0].Taken) {
        $State.Toast = "TREASURE VAULT // Walk to [!] and press [E]"
        $State.ToastTimer = 2.6
    } elseif ($room.Type -eq 'SHOP') {
        $State.Toast = "BLACK MARKET // Walk to items and press [E] to buy"
        $State.ToastTimer = 2.6
    }
}

function Update-Enemies {
    param($State, $Room, [double]$Dt)
    $p = $State.Player
    foreach ($e in $Room.Enemies) {
        if ($e.HP -le 0) { continue }
        if ($e.HitFlash -gt 0) { $e.HitFlash-- }
        $dx = $p.X - $e.X
        $dy = ($p.Y - $e.Y) * 1.75
        $dist = [Math]::Sqrt($dx * $dx + $dy * $dy)
        if ($dist -lt 0.01) { $dist = 0.01 }
        $angleToPlayer = [Math]::Atan2($p.Y - $e.Y, $p.X - $e.X)

        if ($e.IsBoss) {
            $e.Phase = if ($e.HP -lt ($e.MaxHP * 0.5)) { 2 } else { 1 }
            $spd = if ($e.Phase -eq 2) { $e.Speed * 1.4 } else { $e.Speed }
            $mx = ($dx / $dist) * $spd * $Dt
            $my = (($p.Y - $e.Y) / $dist) * $spd * 0.58 * $Dt
            if (-not (Test-SolidTile $Room ($e.X + $mx) $e.Y)) { $e.X = [Math]::Clamp([double]($e.X + $mx), 4.0, 67.0) }
            if (-not (Test-SolidTile $Room $e.X ($e.Y + $my))) { $e.Y = [Math]::Clamp([double]($e.Y + $my), 3.0, 26.0) }

            $e.FireCD -= $Dt
            if ($e.FireCD -le 0) {
                $e.Timer++
                if ($e.Timer % 2 -eq 0) {
                    # Radial bullet nova
                    $spokes = if ($e.Phase -eq 2) { 12 } else { 8 }
                    $spin = $e.Timer * 0.35
                    for ($s = 0; $s -lt $spokes; $s++) {
                        Spawn-EnemyBullet $State $e.X $e.Y ($spin + $s * (2.0 * [Math]::PI / $spokes)) 18.0 'o' $script:C.Red
                    }
                    Play-Sfx 'Plasma'
                    $e.FireCD = if ($e.Phase -eq 2) { 1.15 } else { 1.55 }
                } else {
                    # Aimed triple spread
                    foreach ($off in @(-0.22, 0.0, 0.22)) {
                        Spawn-EnemyBullet $State $e.X $e.Y ($angleToPlayer + $off) 24.0 '*' $script:C.Magenta
                    }
                    Play-Sfx 'Shotgun'
                    $e.FireCD = if ($e.Phase -eq 2) { 0.85 } else { 1.2 }
                }
            }
        } else {
            # Regular enemy movement
            $moveMult = if ($e.Kind -eq 'turret' -and $dist -lt 16.0) { 0.0 } else { 1.0 }
            if ($moveMult -gt 0) {
                $mx = ($dx / $dist) * $e.Speed * $moveMult * $Dt
                $my = (($p.Y - $e.Y) / $dist) * $e.Speed * 0.58 * $moveMult * $Dt
                if (-not (Test-SolidTile $Room ($e.X + $mx) $e.Y)) { $e.X += $mx }
                if (-not (Test-SolidTile $Room $e.X ($e.Y + $my))) { $e.Y += $my }
            }

            if ($e.Kind -eq 'wraith') {
                $e.Timer -= $Dt
                if ($e.Timer -le 0) {
                    $e.Timer = 2.8
                    for ($try = 0; $try -lt 12; $try++) {
                        $tx = $script:Rng.Next(8, 64)
                        $ty = $script:Rng.Next(4, 25)
                        if ($Room.Tiles[$tx, $ty] -eq ' ' -and ([Math]::Abs($tx - $p.X) + [Math]::Abs($ty - $p.Y)) -gt 10) {
                            Add-Particle $e.X $e.Y ':' $script:C.Cyan 6 0.0
                            $e.X = $tx; $e.Y = $ty
                            Add-Particle $e.X $e.Y '+' $script:C.Cyan 6 0.0
                            break
                        }
                    }
                }
            }

            if ($e.Kind -ne 'mite') {
                $e.FireCD -= $Dt
                if ($e.FireCD -le 0) {
                    if ($e.Kind -eq 'wraith') {
                        foreach ($off in @(-0.2, 0.0, 0.2)) { Spawn-EnemyBullet $State $e.X $e.Y ($angleToPlayer + $off) 20.0 '*' $script:C.Magenta }
                        $e.FireCD = 2.0
                    } else {
                        Spawn-EnemyBullet $State $e.X $e.Y $angleToPlayer 21.0 '*' $script:C.Red
                        $e.FireCD = if ($e.Kind -eq 'turret') { 1.35 } else { 1.8 }
                    }
                }
            }
        }

        # Contact damage with player
        if ([Math]::Abs($e.X - $p.X) -le $e.HitW -and [Math]::Abs($e.Y - $p.Y) -le $e.HitH) {
            Hurt-Player $State 1
        }
    }
}

function Render-DungeonFrame {
    param($State)
    $room = $State.Dungeon.Rooms[$State.Dungeon.CurKey]
    $p = $State.Player
    Clear-Frame

    # 1. Arena Frame & Tiles
    $rLabel = switch ($room.Type) {
        'START'    { "SECTOR 0x0$($State.Dungeon.Floor) // ENTRY NODE" }
        'TREASURE' { "SECTOR 0x0$($State.Dungeon.Floor) // TREASURE VAULT" }
        'SHOP'     { "SECTOR 0x0$($State.Dungeon.Floor) // BLACK MARKET" }
        'BOSS'     { "SECTOR 0x0$($State.Dungeon.Floor) // BOSS CHAMBER" }
        default    { "SECTOR 0x0$($State.Dungeon.Floor) // COMBAT NODE" }
    }
    $frameCol = if ($room.Type -eq 'BOSS' -and -not $room.Cleared) { $script:C.Red } else { $script:C.Border }
    Draw-Box 0 0 $script:ArenaW $script:ArenaH $rLabel $frameCol $script:C.Cyan

    for ($y = 1; $y -lt ($script:ArenaH - 1); $y++) {
        for ($x = 1; $x -lt ($script:ArenaW - 1); $x++) {
            $t = $room.Tiles[$x, $y]
            if ($t -eq '#') { Set-Cell $x $y '▓' $script:C.Wall }
            elseif ($t -eq '=') { Set-Cell $x $y '╬' $script:C.Crate }
            elseif ($t -eq '~') { Set-Cell $x $y '~' $script:C.Hazard }
            elseif (($x % 6 -eq 0) -and ($y % 4 -eq 0)) { Set-Cell $x $y '·' $script:C.Floor }
        }
    }

    # Subtle floor controls in START room (zero manual needed)
    if ($room.Type -eq 'START') {
        Draw-Text 20 8  "[ W A S D ] MOVE"      $script:C.Dim
        Draw-Text 42 8  "[ ARROWS ] SHOOT"     $script:C.Dim
        Draw-Text 20 21 "[ SPACE ] DODGE ROLL" $script:C.Dim
        Draw-Text 42 21 "[ Q ] SWAP WEAPON"    $script:C.Dim
    }

    # Doors (Green = Open, Red = Locked)
    $dCol = if ($room.Cleared) { $script:C.DoorOpen } else { $script:C.DoorLock }
    $hGlyph = if ($room.Cleared) { '▲▲▲▲▲▲' } else { '══════' }
    $sGlyph = if ($room.Cleared) { '▼▼▼▼▼▼' } else { '══════' }
    if ($room.Doors.N) { Draw-Text 33 0 $hGlyph $dCol }
    if ($room.Doors.S) { Draw-Text 33 ($script:ArenaH - 1) $sGlyph $dCol }
    if ($room.Doors.W) {
        $vCh = if ($room.Cleared) { [char]'◄' } else { [char]'║' }
        for ($y = 13; $y -le 16; $y++) { Set-Cell 0 $y $vCh $dCol }
    }
    if ($room.Doors.E) {
        $vCh = if ($room.Cleared) { [char]'►' } else { [char]'║' }
        for ($y = 13; $y -le 16; $y++) { Set-Cell ($script:ArenaW - 1) $y $vCh $dCol }
    }

    # Sector Portal (after Boss dies)
    if ($room.PortalActive) {
        $pCol = if (($State.Tick / 5) % 2 -lt 1) { $script:C.Cyan } else { $script:C.Magenta }
        Draw-Text 33 13 "╔═══╗" $pCol
        Draw-Text 33 14 "║(O)║" $pCol
        Draw-Text 33 15 "╚═══╝" $pCol
        Draw-Text 28 16 "NEXT SECTOR [E]" $script:C.Yellow
    }

    # Pedestals (Treasure & Shop)
    foreach ($ped in $room.Pedestals) {
        if ($ped.Taken) { continue }
        $px = [int][Math]::Round($ped.X)
        $py = [int][Math]::Round($ped.Y)
        $pCol = if ($ped.Kind -eq 'Weapon') { $script:C.Gold } elseif ($ped.Kind -eq 'Heal') { $script:C.Green } else { $script:C.Cyan }
        $glyph = if ($ped.Kind -eq 'Weapon') { '[!]' } elseif ($ped.Kind -eq 'Heal') { '[+]' } else { '[^]' }
        Draw-Text ($px - 1) $py $glyph $pCol
        if ($ped.Cost -gt 0) {
            $cCol = if ($p.Bits -ge $ped.Cost) { $script:C.Yellow } else { $script:C.Red }
            Draw-Text ($px - 2) ($py + 1) "$($ped.Cost)b" $cCol
        }
    }

    # Pickups
    foreach ($pk in $room.Pickups) {
        $kx = [int][Math]::Round($pk.X); $ky = [int][Math]::Round($pk.Y)
        if ($pk.Kind -eq 'Bit') { Set-Cell $kx $ky '$' $script:C.Yellow }
        else { Set-Cell $kx $ky '♥' $script:C.Green }
    }

    # Dash Afterimage Trails
    foreach ($tr in $State.Trails) {
        $ch = if ($tr.Life -gt 3) { [char]'o' } else { [char]'·' }
        Set-Cell ([int][Math]::Round($tr.X)) ([int][Math]::Round($tr.Y)) $ch $script:C.Cyan
    }

    # Enemies & Boss
    $activeBoss = $null
    foreach ($e in $room.Enemies) {
        if ($e.HP -le 0) { continue }
        $ex = [int][Math]::Round($e.X); $ey = [int][Math]::Round($e.Y)
        if ($e.IsBoss) {
            $activeBoss = $e
            $bCol = if ($e.HitFlash -gt 0) { $script:C.EnemyHit } else { $script:C.BossCore }
            Draw-Text ($ex - 1) ($ey - 1) "╔▲╗" $bCol
            Draw-Text ($ex - 1) $ey       "◄◈►" $bCol
            Draw-Text ($ex - 1) ($ey + 1) "╚▼╝" $bCol
        } else {
            $eCol = if ($e.HitFlash -gt 0) { $script:C.EnemyHit } else { $script:C[$e.ColorKey] }
            Set-Cell $ex $ey ([char]$e.Char) $eCol
        }
    }

    # Bullets
    foreach ($b in $State.Bullets) {
        Set-Cell ([int][Math]::Round($b.X)) ([int][Math]::Round($b.Y)) ([char]$b.Char) $b.Color
    }

    # Player
    $blinkHide = ($p.InvulnTimer -gt 0 -and ($State.Tick % 4 -lt 2))
    if (-not $blinkHide) {
        $plCol = if ($p.DashTimer -gt 0) { $script:C.PlayerDsh } else { $script:C.Player }
        Set-Cell ([int][Math]::Round($p.X)) ([int][Math]::Round($p.Y)) '@' $plCol
    }

    # Boss HP Bar Banner
    if ($null -ne $activeBoss) {
        Draw-Text 10 1 "$($activeBoss.Name)" $script:C.Red
        Draw-Bar  28 1 34 $activeBoss.HP $activeBoss.MaxHP $script:C.Red $script:C.Dim
    }

    # Contextual Interaction Prompt / Toast Banner
    if ($State.PromptText) {
        $pt = $State.PromptText.Substring(0, [Math]::Min(66, $State.PromptText.Length))
        Draw-Text ([int](36 - $pt.Length / 2)) 28 $pt $script:C.Yellow
    } elseif ($State.ToastTimer -gt 0 -and $State.Toast) {
        $tt = $State.Toast.Substring(0, [Math]::Min(66, $State.Toast.Length))
        Draw-Text ([int](36 - $tt.Length / 2)) 28 $tt $script:C.Cyan
    }

    # 2. Right Sidebar: LIVE MINI-MAP (72..95, Y=0..10)
    Draw-Box 72 0 24 11 "FLOOR 0x0$($State.Dungeon.Floor) MAP" $script:C.Border $script:C.Cyan
    for ($my = 0; $my -lt 5; $my++) {
        for ($mx = 0; $mx -lt 5; $mx++) {
            $key = "$mx,$my"
            if (-not $State.Dungeon.Rooms.ContainsKey($key)) { continue }
            $rm = $State.Dungeon.Rooms[$key]
            $isCur = ($key -eq $State.Dungeon.CurKey)
            # Show if visited OR adjacent to a visited room
            $adjVisited = $false
            foreach ($nb in @("$($mx+1),$my", "$($mx-1),$my", "$mx,$($my+1)", "$mx,$($my-1)")) {
                if ($State.Dungeon.Rooms.ContainsKey($nb) -and $State.Dungeon.Rooms[$nb].Visited) { $adjVisited = $true; break }
            }
            if (-not $rm.Visited -and -not $adjVisited) { continue }

            $sx = 74 + $mx * 4
            $sy = 2 + $my * 2 - [int]($my / 3)   # Compact 5 rows into Y=2..8
            $sy = 2 + $my
            if ($my -ge 0) { $sy = 2 + $my }
            $glyph = if (-not $rm.Visited) { "[?]" }
                     elseif ($rm.Type -eq 'BOSS')     { "[B]" }
                     elseif ($rm.Type -eq 'TREASURE') { "[T]" }
                     elseif ($rm.Type -eq 'SHOP')     { "[$]" }
                     elseif ($rm.Type -eq 'START')    { "[S]" }
                     else                             { "[·]" }
            $mCol = if ($isCur) { $script:C.MapCur }
                    elseif (-not $rm.Visited) { $script:C.Dim }
                    elseif ($rm.Type -eq 'BOSS')     { $script:C.MapBoss }
                    elseif ($rm.Type -eq 'TREASURE') { $script:C.MapGold }
                    elseif ($rm.Type -eq 'SHOP')     { $script:C.MapShop }
                    else                             { $script:C.MapVis }
            Draw-Text $sx ($sy + 1) $glyph $mCol
        }
    }
    Draw-Text 74 9 "B:Boss T:Loot `$:Shop" $script:C.Dim

    # 3. Right Sidebar: WARRIOR HUD (Y=11..21)
    Draw-Box 72 11 24 11 "WARRIOR STATUS" $script:C.Border $script:C.Cyan
    Draw-Text 74 12 "$($p.ClassName)" $script:C.White
    $hearts = [string]::new([char]'♥', [Math]::Min(10, [int][Math]::Ceiling($p.HP / 2.0)))
    $emptyH = [string]::new([char]'♡', [Math]::Max(0, [Math]::Min(10, [int][Math]::Ceiling($p.MaxHP / 2.0)) - $hearts.Length))
    Draw-Text 74 13 "HP:" $script:C.Dim
    Draw-Text 78 13 $hearts $script:C.Red
    Draw-Text (78 + $hearts.Length) 13 $emptyH $script:C.Dim
    Draw-Text 89 13 "$($p.HP)/$($p.MaxHP)" $script:C.White

    Draw-Text 74 15 "DASH:" $script:C.Dim
    $dashReady = [Math]::Max(0.0, $p.DashCooldownMax - $p.DashCD)
    Draw-Bar  80 15 13 $dashReady $p.DashCooldownMax $script:C.Cyan $script:C.Dim

    Draw-Text 74 17 "BITS : $($p.Bits)" $script:C.Yellow
    Draw-Text 74 18 "SCORE: $($State.Score)" $script:C.Green
    Draw-Text 74 19 "KILLS: $($State.Kills)   +DMG:$($p.BonusDmg)" $script:C.Default
    $aliveCnt = @($room.Enemies | Where-Object { $_.HP -gt 0 }).Count
    $rmStat = if ($aliveCnt -gt 0) { "HOSTILES: $aliveCnt" } else { "ROOM CLEARED" }
    Draw-Text 74 20 $rmStat $(if ($aliveCnt -gt 0) { $script:C.Red } else { $script:C.Green })

    # 4. Right Sidebar: WEAPONS & KEYS (Y=22..29)
    Draw-Box 72 22 24 8 "LOADOUT" $script:C.Border $script:C.Cyan
    $w0 = $p.Weapons[0]
    $w1 = if ($p.Weapons.Count -gt 1) { $p.Weapons[1] } else { $null }
    $p0 = if ($p.ActiveSlot -eq 0) { "► " } else { "  " }
    $p1 = if ($p.ActiveSlot -eq 1) { "► " } else { "  " }
    Draw-Text 74 23 "$p0$($w0.Name)" $(if ($p.ActiveSlot -eq 0) { $script:C.Yellow } else { $script:C.Dim })
    if ($null -ne $w1) {
        Draw-Text 74 24 "$p1$($w1.Name)" $(if ($p.ActiveSlot -eq 1) { $script:C.Yellow } else { $script:C.Dim })
    } else {
        Draw-Text 74 24 "  (empty slot)" $script:C.Dim
    }
    $curW = $p.Weapons[$p.ActiveSlot]
    Draw-Text 74 25 "DMG:$($curW.Damage + $p.BonusDmg) $($curW.Short)" $script:C.Cyan
    $mTxt = if (Get-IsMuted) { "MUTE" } else { "SFX " }
    Draw-Text 74 27 "[Q]Swap [E]Use [M]$mTxt" $script:C.Dim
    Draw-Text 74 28 "[P]Pause   [ESC]Exit" $script:C.Dim
}

function Start-DungeonRun {
    param($WarriorDef)
    $startWep = Get-WeaponById $WarriorDef.WeaponId
    $player = [PSCustomObject]@{
        ClassName       = $WarriorDef.Name
        X               = 35.5
        Y               = 14.5
        HP              = [int]$WarriorDef.MaxHP
        MaxHP           = [int]$WarriorDef.MaxHP
        Speed           = [double]$WarriorDef.Speed
        DashCooldownMax = [double]$WarriorDef.DashCD
        DashCD          = 0.0
        DashTimer       = 0.0
        DashVX          = 0.0
        DashVY          = 0.0
        InvulnTimer     = 0.0
        FireCD          = 0.0
        BonusDmg        = 0
        Bits            = 10
        Weapons         = [System.Collections.Generic.List[object]]::new()
        ActiveSlot      = 0
    }
    $player.Weapons.Add($startWep)

    $dungeon = New-DungeonFloor 1 $script:Rng @($startWep.Id)
    $state = [PSCustomObject]@{
        Player     = $player
        Dungeon    = $dungeon
        Bullets    = [System.Collections.Generic.List[object]]::new()
        Trails     = [System.Collections.Generic.List[object]]::new()
        Score      = 0
        Kills      = 0
        Tick       = 0
        Toast      = "CLEAR ROOMS. FIND TREASURE [T]. DEFEAT THE BOSS [B]."
        ToastTimer = 4.0
        PromptText = ""
        Status     = 'Playing'
    }

    Clear-Particles
    Clear-InputQueue
    Start-Sleep -Milliseconds 120
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $lastMs = $sw.ElapsedMilliseconds

    while ($state.Status -eq 'Playing') {
        $nowMs = $sw.ElapsedMilliseconds
        $dt = [Math]::Min(0.06, [Math]::Max(0.005, ($nowMs - $lastMs) / 1000.0))
        $lastMs = $nowMs
        $state.Tick++

        Update-InputState
        if (Test-KeyPressed 'Escape') { $state.Status = 'Quit'; break }
        if (Test-KeyPressed 'M') { [void](Toggle-Mute) }
        if (Test-KeyPressed 'P') {
            Draw-Box 22 12 28 5 "PAUSED" $script:C.Yellow $script:C.Yellow
            Draw-Text 25 14 "[P] Resume   [ESC] Quit" $script:C.White
            Flush-Frame
            while ($true) {
                Start-Sleep -Milliseconds 35
                Update-InputState
                if (Test-KeyPressed 'P') { break }
                if (Test-KeyPressed 'Escape') { $state.Status = 'Quit'; break }
            }
            $lastMs = $sw.ElapsedMilliseconds
            continue
        }

        $p = $state.Player
        $room = $state.Dungeon.Rooms[$state.Dungeon.CurKey]

        if ($p.FireCD -gt 0) { $p.FireCD -= $dt }
        if ($p.DashCD -gt 0) { $p.DashCD -= $dt }
        if ($p.InvulnTimer -gt 0) { $p.InvulnTimer -= $dt }
        if ($state.ToastTimer -gt 0) { $state.ToastTimer -= $dt }

        # Swap Weapons
        if ((Test-KeyPressed 'Q' -or Test-KeyPressed 'Tab') -and $p.Weapons.Count -gt 1) {
            $p.ActiveSlot = ($p.ActiveSlot + 1) % $p.Weapons.Count
            Play-Sfx 'Select'
        }

        # Movement Input (WASD)
        $mx = 0.0; $my = 0.0
        if (Test-KeyDown 'W') { $my -= 1.0 }
        if (Test-KeyDown 'S') { $my += 1.0 }
        if (Test-KeyDown 'A') { $mx -= 1.0 }
        if (Test-KeyDown 'D') { $mx += 1.0 }
        if ($mx -ne 0.0 -and $my -ne 0.0) { $mx *= 0.7071; $my *= 0.7071 }

        # Dodge-Roll (Space)
        if ((Test-KeyPressed 'Space') -and $p.DashCD -le 0.0 -and $p.DashTimer -le 0.0) {
            $ddx = if ($mx -ne 0 -or $my -ne 0) { $mx } else { 1.0 }
            $ddy = if ($mx -ne 0 -or $my -ne 0) { $my } else { 0.0 }
            $p.DashVX = $ddx * ($p.Speed * 2.55)
            $p.DashVY = $ddy * ($p.Speed * 2.55 * 0.58)
            $p.DashTimer = 0.19
            $p.DashCD = $p.DashCooldownMax
            Play-Sfx 'Dash'
        }

        # Apply movement with smooth wall sliding
        if ($p.DashTimer -gt 0.0) {
            $p.DashTimer -= $dt
            $state.Trails.Add([PSCustomObject]@{ X = $p.X; Y = $p.Y; Life = 6 })
            $nx = $p.X + $p.DashVX * $dt
            $ny = $p.Y + $p.DashVY * $dt
        } else {
            $nx = $p.X + $mx * $p.Speed * $dt
            $ny = $p.Y + $my * $p.Speed * 0.58 * $dt
        }
        if (-not (Test-SolidTile $room $nx $p.Y)) { $p.X = $nx }
        if (-not (Test-SolidTile $room $p.X $ny)) { $p.Y = $ny }

        # Hazard floor damage (ignored while dashing!)
        $curTile = $room.Tiles[[int][Math]::Round($p.X), [int][Math]::Round($p.Y)]
        if ($curTile -eq '~' -and $p.DashTimer -le 0.0) { Hurt-Player $state 1 }

        # Twin-Stick Shooting (Arrow Keys)
        $sx = 0.0; $sy = 0.0
        if (Test-KeyDown 'Up')    { $sy -= 1.0 }
        if (Test-KeyDown 'Down')  { $sy += 1.0 }
        if (Test-KeyDown 'Left')  { $sx -= 1.0 }
        if (Test-KeyDown 'Right') { $sx += 1.0 }
        if (($sx -ne 0.0 -or $sy -ne 0.0) -and $p.FireCD -le 0.0) {
            if ($sx -ne 0.0 -and $sy -ne 0.0) { $sx *= 0.7071; $sy *= 0.7071 }
            Spawn-PlayerShots $state $sx $sy
        }

        # Update Trails
        for ($i = $state.Trails.Count - 1; $i -ge 0; $i--) {
            $state.Trails[$i].Life--
            if ($state.Trails[$i].Life -le 0) { $state.Trails.RemoveAt($i) }
        }

        # Update Bullets
        for ($i = $state.Bullets.Count - 1; $i -ge 0; $i--) {
            $b = $state.Bullets[$i]
            $b.Life -= $dt
            if ($b.Life -le 0) { $state.Bullets.RemoveAt($i); continue }

            $nextX = $b.X + $b.VX * $dt
            $nextY = $b.Y + $b.VY * $dt
            $ix = [int][Math]::Round($nextX)
            $iy = [int][Math]::Round($nextY)

            # Check crate hit first
            if ($ix -gt 0 -and $ix -lt ($script:ArenaW - 1) -and $iy -gt 0 -and $iy -lt ($script:ArenaH - 1) -and $room.Tiles[$ix, $iy] -eq '=') {
                $room.Tiles[$ix, $iy] = ' '
                Play-Sfx 'Crate'
                Add-Particle $ix $iy '#' $script:C.Crate 8 -0.1
                if ($script:Rng.Next(0, 100) -lt 55) {
                    $room.Pickups.Add([PSCustomObject]@{ X = $ix; Y = $iy; Kind = 'Bit'; Value = 3 })
                } elseif ($script:Rng.Next(0, 100) -lt 25) {
                    $room.Pickups.Add([PSCustomObject]@{ X = $ix; Y = $iy; Kind = 'Heart'; Value = 2 })
                }
                if ($b.Explosive) { Trigger-Explosion $state $room $ix $iy $b.Damage }
                if (-not $b.Pierce) { $state.Bullets.RemoveAt($i); continue }
            }

            # Wall collision / Ricochet bounce
            $hitX = Test-SolidTile $room $nextX $b.Y
            $hitY = Test-SolidTile $room $b.X $nextY
            if ($hitX -or $hitY) {
                if ($b.Bounces -gt 0) {
                    if ($hitX) { $b.VX = -$b.VX }
                    if ($hitY) { $b.VY = -$b.VY }
                    $b.Bounces--
                    Play-Sfx 'Move'
                    Add-Particle $b.X $b.Y '*' $script:C.Magenta 4 0.0
                } else {
                    if ($b.Explosive) { Trigger-Explosion $state $room $b.X $b.Y $b.Damage }
                    else { Add-Particle $b.X $b.Y '·' $b.Color 4 0.0 }
                    $state.Bullets.RemoveAt($i)
                    continue
                }
            } else {
                $b.X = $nextX; $b.Y = $nextY
            }

            # Entity collision
            if ($b.FromPlayer) {
                $consumed = $false
                foreach ($e in $room.Enemies) {
                    if ($e.HP -le 0) { continue }
                    if ($b.Pierce -and $b.HitIds.Contains($e.Id)) { continue }
                    if ([Math]::Abs($b.X - $e.X) -le $e.HitW -and [Math]::Abs($b.Y - $e.Y) -le $e.HitH) {
                        if ($b.Explosive) {
                            Trigger-Explosion $state $room $b.X $b.Y $b.Damage
                            $consumed = $true; break
                        } else {
                            Damage-Enemy $state $room $e $b.Damage
                            if ($b.Pierce) { $b.HitIds.Add($e.Id) }
                            else { $consumed = $true; break }
                        }
                    }
                }
                if ($consumed) { $state.Bullets.RemoveAt($i); continue }
            } else {
                if ([Math]::Abs($b.X - $p.X) -le 1.0 -and [Math]::Abs($b.Y - $p.Y) -le 0.85) {
                    Hurt-Player $state 1
                    $state.Bullets.RemoveAt($i)
                    continue
                }
            }
        }

        # Update Enemies & Room Clear Check
        Update-Enemies $state $room $dt
        if (-not $room.Cleared) {
            $alive = 0
            foreach ($e in $room.Enemies) { if ($e.HP -gt 0) { $alive++ } }
            if ($alive -eq 0) {
                $room.Cleared = $true
                Play-Sfx 'DoorOpen'
                if ($room.Type -eq 'BOSS') {
                    $room.PortalActive = $true
                    $state.Score += 300 * $state.Dungeon.Floor
                    $state.Toast = "BOSS TERMINATED! STEP INTO PORTAL [O] & PRESS [E]"
                    $state.ToastTimer = 5.0
                } else {
                    $state.Toast = "ROOM CLEARED! DOORS UNLOCKED"
                    $state.ToastTimer = 2.0
                }
            }
        }

        # Collect Pickups (with gentle magnetism)
        for ($i = $room.Pickups.Count - 1; $i -ge 0; $i--) {
            $pk = $room.Pickups[$i]
            $dx = $p.X - $pk.X; $dy = $p.Y - $pk.Y
            $dSq = $dx * $dx + $dy * $dy
            if ($dSq -lt 36.0 -and $dSq -gt 0.1) {
                $d = [Math]::Sqrt($dSq)
                $pk.X += ($dx / $d) * 20.0 * $dt
                $pk.Y += ($dy / $d) * 14.0 * $dt
            }
            if ($dSq -le 2.5) {
                if ($pk.Kind -eq 'Bit') {
                    $p.Bits += $pk.Value
                    $state.Score += $pk.Value * 10
                    Play-Sfx 'Pickup'
                    Add-Particle $p.X ($p.Y - 1) "+$($pk.Value)b" $script:C.Yellow 10 -0.2
                } else {
                    $p.HP = [Math]::Min($p.MaxHP, $p.HP + $pk.Value)
                    Play-Sfx 'Pickup'
                    Add-Particle $p.X ($p.Y - 1) "+$($pk.Value) HP" $script:C.Green 10 -0.2
                }
                $room.Pickups.RemoveAt($i)
            }
        }

        # Pedestal & Portal Interactions ([E])
        $state.PromptText = ""
        if ($room.PortalActive -and [Math]::Abs($p.X - 35.5) -le 3.5 -and [Math]::Abs($p.Y - 14.5) -le 2.5) {
            $state.PromptText = "[E] ENTER SECTOR 0x0$($state.Dungeon.Floor + 1)"
            if (Test-KeyPressed 'E') {
                Play-Sfx 'Portal'
                $nextFloor = $state.Dungeon.Floor + 1
                $ownedIds = @($p.Weapons | ForEach-Object { $_.Id })
                $state.Dungeon = New-DungeonFloor $nextFloor $script:Rng $ownedIds
                $p.HP = [Math]::Min($p.MaxHP, $p.HP + 4)
                $p.X = 35.5; $p.Y = 14.5
                $state.Bullets.Clear(); $state.Trails.Clear(); Clear-Particles
                $state.Toast = "DESCENDED TO SECTOR 0x0$nextFloor (+4 HP REPAIRED)"
                $state.ToastTimer = 3.5
                continue
            }
        } else {
            foreach ($ped in $room.Pedestals) {
                if ($ped.Taken) { continue }
                if ([Math]::Abs($p.X - $ped.X) -le 3.2 -and [Math]::Abs($p.Y - $ped.Y) -le 2.2) {
                    $costTxt = if ($ped.Cost -gt 0) { " ($($ped.Cost) BITS)" } else { " (FREE)" }
                    $state.PromptText = "[E] $($ped.Label)$costTxt"
                    if (Test-KeyPressed 'E') {
                        if ($p.Bits -lt $ped.Cost) {
                            Play-Sfx 'Hurt'
                            $state.Toast = "NOT ENOUGH BITS!"
                            $state.ToastTimer = 1.6
                        } else {
                            $p.Bits -= $ped.Cost
                            Play-Sfx 'Buy'
                            if ($ped.Kind -eq 'Heal') {
                                $p.HP = [Math]::Min($p.MaxHP, $p.HP + 4)
                                $ped.Taken = $true
                                Add-Particle $p.X ($p.Y - 1) "+4 HP" $script:C.Green 14 -0.2
                            } elseif ($ped.Kind -eq 'Damage') {
                                $p.BonusDmg += 2
                                $ped.Taken = $true
                                Add-Particle $p.X ($p.Y - 1) "+2 DMG!" $script:C.Cyan 14 -0.2
                            } elseif ($ped.Kind -eq 'Weapon') {
                                $newW = $ped.Weapon
                                if ($p.Weapons.Count -lt 2) {
                                    $p.Weapons.Add($newW)
                                    $p.ActiveSlot = 1
                                    $ped.Taken = $true
                                } else {
                                    # Swap active weapon with pedestal so nothing is lost
                                    $oldW = $p.Weapons[$p.ActiveSlot]
                                    $p.Weapons[$p.ActiveSlot] = $newW
                                    $ped.Weapon = $oldW
                                    $ped.Cost = 0
                                    $ped.Label = "$($oldW.Name) ($($oldW.Tag))"
                                }
                                $state.Toast = "EQUIPPED: $($newW.Name)!"
                                $state.ToastTimer = 2.5
                            }
                        }
                    }
                    break
                }
            }
        }

        # Door Transitions (when Room is Cleared)
        if ($room.Cleared) {
            if ($room.Doors.N -and $p.Y -le 1.35 -and $p.X -ge 32 -and $p.X -le 39 -and $my -lt 0) {
                Enter-Room $state $room.X ($room.Y - 1) 35.5 27.0
            } elseif ($room.Doors.S -and $p.Y -ge 27.65 -and $p.X -ge 32 -and $p.X -le 39 -and $my -gt 0) {
                Enter-Room $state $room.X ($room.Y + 1) 35.5 2.0
            } elseif ($room.Doors.W -and $p.X -le 1.55 -and $p.Y -ge 12 -and $p.Y -le 17 -and $mx -lt 0) {
                Enter-Room $state ($room.X - 1) $room.Y 68.5 14.5
            } elseif ($room.Doors.E -and $p.X -ge 69.45 -and $p.Y -ge 12 -and $p.Y -le 17 -and $mx -gt 0) {
                Enter-Room $state ($room.X + 1) $room.Y 2.5 14.5
            }
        }

        Render-DungeonFrame $state
        Flush-Frame

        $frameMs = $sw.ElapsedMilliseconds - $nowMs
        $sleepMs = [int](33 - $frameMs)
        if ($sleepMs -gt 1) { Start-Sleep -Milliseconds $sleepMs }
    }

    return $state
}