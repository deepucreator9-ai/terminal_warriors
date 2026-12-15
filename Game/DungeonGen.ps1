$script:ArenaW = 72
$script:ArenaH = 30

function New-RoomTiles {
    param([string]$Type, [System.Random]$Rng)
    $tiles = [char[,]]::new($script:ArenaW, $script:ArenaH)
    for ($x = 0; $x -lt $script:ArenaW; $x++) {
        for ($y = 0; $y -lt $script:ArenaH; $y++) {
            if ($x -eq 0 -or $x -eq ($script:ArenaW - 1) -or $y -eq 0 -or $y -eq ($script:ArenaH - 1)) {
                $tiles[$x, $y] = '#'
            } else {
                $tiles[$x, $y] = ' '
            }
        }
    }

    if ($Type -eq 'START' -or $Type -eq 'TREASURE' -or $Type -eq 'SHOP') {
        # Decorative corner pillars only
        foreach ($pt in @(@(10,5), @(11,5), @(60,5), @(61,5), @(10,24), @(11,24), @(60,24), @(61,24))) {
            $tiles[$pt[0], $pt[1]] = '#'
        }
        return ,$tiles
    }

    if ($Type -eq 'BOSS') {
        # Four tactical cover blocks in Boss arena
        foreach ($b in @(@(16,8), @(52,8), @(16,19), @(52,19))) {
            for ($dx = 0; $dx -lt 4; $dx++) {
                for ($dy = 0; $dy -lt 2; $dy++) {
                    $tiles[($b[0] + $dx), ($b[1] + $dy)] = '#'
                }
            }
        }
        return ,$tiles
    }

    # Procedural COMBAT room layouts
    $pattern = $Rng.Next(0, 4)
    switch ($pattern) {
        0 {
            # Four symmetric pillars + crates
            foreach ($p in @(@(18,8), @(50,8), @(18,19), @(50,19))) {
                for ($dx = 0; $dx -lt 4; $dx++) {
                    for ($dy = 0; $dy -lt 2; $dy++) { $tiles[($p[0]+$dx), ($p[1]+$dy)] = '#' }
                }
            }
            foreach ($c in @(@(34,14), @(37,14), @(12,14), @(59,14))) { $tiles[$c[0], $c[1]] = '=' }
        }
        1 {
            # Center bunker + memory leak strips
            for ($x = 30; $x -le 41; $x++) { $tiles[$x, 10] = '#'; $tiles[$x, 19] = '#' }
            for ($x = 14; $x -le 22; $x++) { $tiles[$x, 14] = '~' }
            for ($x = 49; $x -le 57; $x++) { $tiles[$x, 14] = '~' }
            foreach ($c in @(@(24,7), @(47,7), @(24,22), @(47,22))) { $tiles[$c[0], $c[1]] = '=' }
        }
        2 {
            # Cross cover + destructible barricade crates
            for ($y = 6; $y -le 10; $y++)  { $tiles[24, $y] = '#'; $tiles[47, $y] = '#' }
            for ($y = 19; $y -le 23; $y++) { $tiles[24, $y] = '#'; $tiles[47, $y] = '#' }
            for ($x = 32; $x -le 39; $x += 2) { $tiles[$x, 14] = '=' }
        }
        3 {
            # Acid pools + scattered crates
            foreach ($pool in @(@(18,10), @(48,10), @(18,18), @(48,18))) {
                for ($dx = 0; $dx -lt 5; $dx++) {
                    for ($dy = 0; $dy -lt 2; $dy++) { $tiles[($pool[0]+$dx), ($pool[1]+$dy)] = '~' }
                }
            }
            foreach ($c in @(@(35,8), @(35,21), @(12,14), @(59,14), @(35,14))) { $tiles[$c[0], $c[1]] = '=' }
        }
    }
    return ,$tiles
}

function New-EnemyObject {
    param([string]$Kind, [double]$X, [double]$Y, [int]$Floor, [int]$Id)
    $scale = 1.0 + ($Floor - 1) * 0.25
    switch ($Kind) {
        'mite' {
            return [PSCustomObject]@{
                Id = $Id; Kind = 'mite'; Name = 'Bit-Mite'; Char = 'm'; ColorKey = 'Red'
                X = $X; Y = $Y; HP = [int][Math]::Round(12 * $scale); MaxHP = [int][Math]::Round(12 * $scale)
                Speed = 12.5; FireCD = 99.0; HitFlash = 0; IsBoss = $false; Phase = 1; Timer = 0.0
                Score = 50; HitW = 1.2; HitH = 1.0
            }
        }
        'turret' {
            return [PSCustomObject]@{
                Id = $Id; Kind = 'turret'; Name = 'Turret Node'; Char = 'T'; ColorKey = 'Orange'
                X = $X; Y = $Y; HP = [int][Math]::Round(18 * $scale); MaxHP = [int][Math]::Round(18 * $scale)
                Speed = 3.5; FireCD = 1.3; HitFlash = 0; IsBoss = $false; Phase = 1; Timer = 0.0
                Score = 80; HitW = 1.2; HitH = 1.0
            }
        }
        'worm' {
            return [PSCustomObject]@{
                Id = $Id; Kind = 'worm'; Name = 'Split-Worm'; Char = 'S'; ColorKey = 'Magenta'
                X = $X; Y = $Y; HP = [int][Math]::Round(24 * $scale); MaxHP = [int][Math]::Round(24 * $scale)
                Speed = 8.0; FireCD = 1.9; HitFlash = 0; IsBoss = $false; Phase = 1; Timer = 0.0
                Score = 100; HitW = 1.2; HitH = 1.0
            }
        }
        'wraith' {
            return [PSCustomObject]@{
                Id = $Id; Kind = 'wraith'; Name = 'Phase-Wraith'; Char = 'W'; ColorKey = 'Cyan'
                X = $X; Y = $Y; HP = [int][Math]::Round(20 * $scale); MaxHP = [int][Math]::Round(20 * $scale)
                Speed = 6.5; FireCD = 1.7; HitFlash = 0; IsBoss = $false; Phase = 1; Timer = 2.4
                Score = 120; HitW = 1.2; HitH = 1.0
            }
        }
        'boss' {
            $names = @('FIREWALL TITAN', 'HYDRA DAEMON', 'KERNEL OVERLORD')
            $bName = $names[($Floor - 1) % $names.Count]
            $hp = [int][Math]::Round(110 + ($Floor - 1) * 55)
            return [PSCustomObject]@{
                Id = $Id; Kind = 'boss'; Name = $bName; Char = 'B'; ColorKey = 'BossCore'
                X = 35.5; Y = 14.5; HP = $hp; MaxHP = $hp
                Speed = 6.2; FireCD = 1.2; HitFlash = 0; IsBoss = $true; Phase = 1; Timer = 0.0
                Score = 500 * $Floor; HitW = 2.4; HitH = 1.7
            }
        }
    }
}

function New-DungeonFloor {
    param([int]$Floor, [System.Random]$Rng, [string[]]$OwnedWeaponIds)
    $map = @{}
    $coords = [System.Collections.Generic.List[string]]::new()
    $map["2,2"] = @{ X = 2; Y = 2; Type = 'START' }
    $coords.Add("2,2")

    $targetRooms = [Math]::Min(11, 6 + $Floor)
    $dirs = @(@(0,-1), @(0,1), @(-1,0), @(1,0))

    $guard = 0
    while ($map.Count -lt $targetRooms -and $guard -lt 200) {
        $guard++
        $baseKey = $coords[$Rng.Next(0, $coords.Count)]
        $base = $map[$baseKey]
        $d = $dirs[$Rng.Next(0, 4)]
        $nx = $base.X + $d[0]
        $ny = $base.Y + $d[1]
        $nKey = "$nx,$ny"
        if ($nx -ge 0 -and $nx -le 4 -and $ny -ge 0 -and $ny -le 4 -and -not $map.ContainsKey($nKey)) {
            $map[$nKey] = @{ X = $nx; Y = $ny; Type = 'COMBAT' }
            $coords.Add($nKey)
        }
    }

    # Assign BOSS (farthest from 2,2), TREASURE, and SHOP
    $nonStart = @($map.Values | Where-Object { $_.Type -ne 'START' } | Sort-Object { -([Math]::Abs($_.X - 2) + [Math]::Abs($_.Y - 2)) })
    $nonStart[0].Type = 'BOSS'
    if ($nonStart.Count -ge 2) { $nonStart[1].Type = 'TREASURE' }
    if ($nonStart.Count -ge 3) { $nonStart[$nonStart.Count - 1].Type = 'SHOP' }

    # Build full room objects
    $rooms = @{}
    $nextEid = 1
    foreach ($key in $map.Keys) {
        $m = $map[$key]
        $doors = @{
            N = $map.ContainsKey("$($m.X),$($m.Y - 1)")
            S = $map.ContainsKey("$($m.X),$($m.Y + 1)")
            W = $map.ContainsKey("$($m.X - 1),$($m.Y)")
            E = $map.ContainsKey("$($m.X + 1),$($m.Y)")
        }
        $tiles = New-RoomTiles $m.Type $Rng
        $enemies = [System.Collections.Generic.List[object]]::new()
        $pedestals = [System.Collections.Generic.List[object]]::new()
        $pickups = [System.Collections.Generic.List[object]]::new()

        if ($m.Type -eq 'COMBAT') {
            $count = [Math]::Min(7, 3 + $Floor + $Rng.Next(0, 2))
            $kinds = if ($Floor -eq 1) { @('mite', 'turret', 'worm') } else { @('mite', 'turret', 'worm', 'wraith') }
            for ($i = 0; $i -lt $count; $i++) {
                for ($try = 0; $try -lt 30; $try++) {
                    $ex = $Rng.Next(12, 60)
                    $ey = $Rng.Next(6, 24)
                    if ($tiles[$ex, $ey] -eq ' ') {
                        $k = $kinds[$Rng.Next(0, $kinds.Count)]
                        $enemies.Add((New-EnemyObject $k $ex $ey $Floor $nextEid))
                        $nextEid++
                        break
                    }
                }
            }
        } elseif ($m.Type -eq 'BOSS') {
            $enemies.Add((New-EnemyObject 'boss' 35.5 14.5 $Floor $nextEid))
            $nextEid++
        } elseif ($m.Type -eq 'TREASURE') {
            $wep = Get-RandomWeapon $Rng $OwnedWeaponIds
            $pedestals.Add([PSCustomObject]@{
                X = 35.5; Y = 14.5; Kind = 'Weapon'; Cost = 0; Weapon = $wep
                Label = "$($wep.Name) ($($wep.Tag))"; Taken = $false
            })
        } elseif ($m.Type -eq 'SHOP') {
            $shopWep = Get-RandomWeapon $Rng $OwnedWeaponIds
            $pedestals.Add([PSCustomObject]@{
                X = 20.0; Y = 14.5; Kind = 'Heal'; Cost = 12; Weapon = $null
                Label = 'Med-Patch (+4 HP)'; Taken = $false
            })
            $pedestals.Add([PSCustomObject]@{
                X = 35.5; Y = 14.5; Kind = 'Damage'; Cost = 22; Weapon = $null
                Label = 'Overclock Chip (+2 DMG)'; Taken = $false
            })
            $pedestals.Add([PSCustomObject]@{
                X = 51.0; Y = 14.5; Kind = 'Weapon'; Cost = 28; Weapon = $shopWep
                Label = "$($shopWep.Name)"; Taken = $false
            })
        }

        $rooms[$key] = [PSCustomObject]@{
            X            = $m.X
            Y            = $m.Y
            Type         = $m.Type
            Doors        = $doors
            Tiles        = $tiles
            Enemies      = $enemies
            Pedestals    = $pedestals
            Pickups      = $pickups
            Visited      = ($m.Type -eq 'START')
            Cleared      = ($m.Type -in @('START', 'TREASURE', 'SHOP'))
            PortalActive = $false
        }
    }

    return [PSCustomObject]@{
        Floor    = $Floor
        Rooms    = $rooms
        CurKey   = '2,2'
    }
}
