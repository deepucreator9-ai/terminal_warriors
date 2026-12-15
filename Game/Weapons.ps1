function Get-WeaponCatalog {
    return @(
        [PSCustomObject]@{
            Id = 'pulse'; Name = 'Pulse Blaster'; Short = 'PULSE'
            Damage = 6; Cooldown = 0.21; Speed = 46.0; Pellets = 1; Spread = 0.0
            Pierce = $false; Bounces = 0; Explosive = $false
            Char = '*'; ColorKey = 'Cyan'; Sfx = 'Shoot'
            Tag = 'Balanced plasma bolts'
        }
        [PSCustomObject]@{
            Id = 'shotgun'; Name = 'Scatter Bus'; Short = 'SCATTER'
            Damage = 5; Cooldown = 0.46; Speed = 40.0; Pellets = 3; Spread = 0.26
            Pierce = $false; Bounces = 0; Explosive = $false
            Char = 'o'; ColorKey = 'Orange'; Sfx = 'Shotgun'
            Tag = '3-way close burst'
        }
        [PSCustomObject]@{
            Id = 'smg'; Name = 'Twin-Thread SMG'; Short = 'TWIN-SMG'
            Damage = 3; Cooldown = 0.10; Speed = 50.0; Pellets = 1; Spread = 0.14
            Pierce = $false; Bounces = 0; Explosive = $false
            Char = '-'; ColorKey = 'Green'; Sfx = 'Shoot'
            Tag = 'Ultra-rapid stream'
        }
        [PSCustomObject]@{
            Id = 'rail'; Name = 'Rail Compiler'; Short = 'RAILGUN'
            Damage = 12; Cooldown = 0.48; Speed = 68.0; Pellets = 1; Spread = 0.0
            Pierce = $true; Bounces = 0; Explosive = $false
            Char = '='; ColorKey = 'Yellow'; Sfx = 'Rail'
            Tag = 'Pierces all enemies'
        }
        [PSCustomObject]@{
            Id = 'disc'; Name = 'Ricochet Disc'; Short = 'RICOCHET'
            Damage = 7; Cooldown = 0.28; Speed = 44.0; Pellets = 1; Spread = 0.0
            Pierce = $false; Bounces = 2; Explosive = $false
            Char = 'O'; ColorKey = 'Magenta'; Sfx = 'Shoot'
            Tag = 'Bounces off walls x2'
        }
        [PSCustomObject]@{
            Id = 'plasma'; Name = 'Plasma Cannon'; Short = 'PLASMA'
            Damage = 15; Cooldown = 0.62; Speed = 30.0; Pellets = 1; Spread = 0.0
            Pierce = $false; Bounces = 0; Explosive = $true
            Char = '@'; ColorKey = 'Red'; Sfx = 'Plasma'
            Tag = 'Explosive AoE blast'
        }
    )
}

function Get-WeaponById {
    param([string]$Id)
    foreach ($w in (Get-WeaponCatalog)) {
        if ($w.Id -eq $Id) { return $w }
    }
    return (Get-WeaponCatalog)[0]
}

function Get-RandomWeapon {
    param([System.Random]$Rng, [string[]]$ExcludeIds = @())
    $pool = @(Get-WeaponCatalog | Where-Object { $ExcludeIds -notcontains $_.Id })
    if ($pool.Count -eq 0) { $pool = @(Get-WeaponCatalog) }
    return $pool[$Rng.Next(0, $pool.Count)]
}