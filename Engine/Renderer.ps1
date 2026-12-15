$script:ScreenW = 96
$script:ScreenH = 30
$script:BufSize = $script:ScreenW * $script:ScreenH
$script:CharBuf = [char[]]::new($script:BufSize)
$script:ColorBuf = [string[]]::new($script:BufSize)
$script:ShakeFrames = 0
$script:FlashFrames = 0
$script:Particles = [System.Collections.Generic.List[object]]::new()

function New-Color {
    param([int[]]$Fg, [int[]]$Bg = @(9, 12, 18))
    return "`e[38;2;$($Fg[0]);$($Fg[1]);$($Fg[2])m`e[48;2;$($Bg[0]);$($Bg[1]);$($Bg[2])m"
}

$script:C = @{
    Default   = New-Color @(210, 222, 238)
    Dim       = New-Color @(85, 100, 120)
    Floor     = New-Color @(38, 48, 64)
    Border    = New-Color @(55, 165, 225)
    BorderHi  = New-Color @(120, 235, 255)
    Wall      = New-Color @(115, 140, 175) @(22, 30, 44)
    Crate     = New-Color @(235, 175, 80)  @(48, 34, 16)
    Hazard    = New-Color @(195, 75, 255)  @(36, 14, 52)
    DoorOpen  = New-Color @(80, 245, 150)  @(14, 46, 32)
    DoorLock  = New-Color @(255, 75, 95)   @(55, 14, 22)
    Cyan      = New-Color @(70, 235, 255)
    Green     = New-Color @(80, 245, 145)
    Yellow    = New-Color @(255, 215, 75)
    Gold      = New-Color @(255, 195, 45)
    Orange    = New-Color @(255, 140, 60)
    Red       = New-Color @(255, 75, 95)
    Magenta   = New-Color @(225, 95, 255)
    White     = New-Color @(248, 252, 255)
    EnemyHit  = New-Color @(255, 255, 255) @(150, 150, 170)
    BossCore  = New-Color @(255, 95, 220)  @(60, 14, 46)
    Player    = New-Color @(80, 250, 255)  @(14, 42, 54)
    PlayerDsh = New-Color @(255, 240, 110) @(48, 44, 14)
    Flash     = New-Color @(255, 255, 255) @(110, 20, 32)
    MapCur    = New-Color @(10, 14, 22)    @(75, 235, 255)
    MapBoss   = New-Color @(255, 85, 105)  @(46, 14, 22)
    MapGold   = New-Color @(255, 215, 75)  @(44, 36, 12)
    MapShop   = New-Color @(85, 240, 175)  @(14, 42, 34)
    MapVis    = New-Color @(165, 190, 220) @(24, 34, 48)
}

$script:BlankChars    = [char[]]::new($script:BufSize)
$script:DefaultColors = [string[]]::new($script:BufSize)
$script:FlashColors   = [string[]]::new($script:BufSize)
for ($i = 0; $i -lt $script:BufSize; $i++) {
    $script:BlankChars[$i]    = [char]' '
    $script:DefaultColors[$i] = $script:C.Default
    $script:FlashColors[$i]   = $script:C.Flash
}

if (-not ("TWRenderer" -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Text;

public static class TWRenderer {
    public static string BuildFrame(char[] chars, string[] colors, int w, int h, int ox, int oy, string defaultColor) {
        StringBuilder sb = new StringBuilder(16384);
        string lastColor = "";
        for (int y = 0; y < h; y++) {
            sb.Append("\x1b[").Append(y + 1).Append(";1H");
            int sy = y - oy;
            for (int x = 0; x < w; x++) {
                int sx = x - ox;
                string col;
                char ch;
                if (sx >= 0 && sx < w && sy >= 0 && sy < h) {
                    int idx = sy * w + sx;
                    col = colors[idx];
                    ch = chars[idx];
                } else {
                    col = defaultColor;
                    ch = ' ';
                }
                if (!string.Equals(col, lastColor, StringComparison.Ordinal)) {
                    sb.Append(col);
                    lastColor = col;
                }
                sb.Append(ch);
            }
        }
        sb.Append("\x1b[0m");
        return sb.ToString();
    }
}
'@
}

function Enter-TerminalMode {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    [Console]::Write("`e[?1049h`e[?25l`e[?7l`e[2J")
}

function Exit-TerminalMode {
    [Console]::Write("`e[?7h`e[?25h`e[0m`e[?1049l")
}

function Test-TerminalSize {
    return ([Console]::WindowWidth -ge $script:ScreenW -and [Console]::WindowHeight -ge $script:ScreenH)
}

function Clear-Frame {
    $srcColor = if ($script:FlashFrames -gt 0) { $script:FlashFrames--; $script:FlashColors } else { $script:DefaultColors }
    [Array]::Copy($script:BlankChars, $script:CharBuf, $script:BufSize)
    [Array]::Copy($srcColor, $script:ColorBuf, $script:BufSize)
}

function Set-Cell {
    param([int]$X, [int]$Y, [char]$Ch, [string]$Color = $script:C.Default)
    if ($X -lt 0 -or $X -ge $script:ScreenW -or $Y -lt 0 -or $Y -ge $script:ScreenH) { return }
    $idx = $Y * $script:ScreenW + $X
    $script:CharBuf[$idx] = $Ch
    $script:ColorBuf[$idx] = $Color
}

function Draw-Text {
    param([int]$X, [int]$Y, [string]$Text, [string]$Color = $script:C.Default)
    if ($Y -lt 0 -or $Y -ge $script:ScreenH -or [string]::IsNullOrEmpty($Text)) { return }
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $px = $X + $i
        if ($px -ge 0 -and $px -lt $script:ScreenW) {
            $idx = $Y * $script:ScreenW + $px
            $script:CharBuf[$idx] = $Text[$i]
            $script:ColorBuf[$idx] = $Color
        }
    }
}

function Draw-Box {
    param(
        [int]$X, [int]$Y, [int]$W, [int]$H,
        [string]$Title = "",
        [string]$Color = $script:C.Border,
        [string]$TitleColor = $script:C.Cyan
    )
    if ($W -lt 2 -or $H -lt 2) { return }
    $horiz = [string]::new([char]'═', $W - 2)
    Draw-Text $X $Y ("╔" + $horiz + "╗") $Color
    Draw-Text $X ($Y + $H - 1) ("╚" + $horiz + "╝") $Color
    for ($row = 1; $row -lt $H - 1; $row++) {
        Set-Cell $X ($Y + $row) '║' $Color
        Set-Cell ($X + $W - 1) ($Y + $row) '║' $Color
    }
    if ($Title) {
        Draw-Text ($X + 2) $Y (" $Title ") $TitleColor
    }
}

function Draw-Bar {
    param(
        [int]$X, [int]$Y, [int]$W,
        [double]$Value, [double]$Max,
        [string]$FillColor = $script:C.Green,
        [string]$EmptyColor = $script:C.Dim
    )
    $ratio = if ($Max -gt 0) { [Math]::Clamp($Value / $Max, 0.0, 1.0) } else { 0.0 }
    $filled = [int][Math]::Round($ratio * $W)
    for ($i = 0; $i -lt $W; $i++) {
        if ($i -lt $filled) { Set-Cell ($X + $i) $Y '█' $FillColor }
        else { Set-Cell ($X + $i) $Y '░' $EmptyColor }
    }
}

function Add-ScreenShake { param([int]$Frames = 4) $script:ShakeFrames = [Math]::Max($script:ShakeFrames, $Frames) }
function Add-ScreenFlash { param([int]$Frames = 2) $script:FlashFrames = [Math]::Max($script:FlashFrames, $Frames) }

function Add-Particle {
    param([double]$X, [double]$Y, [string]$Text, [string]$Color = $script:C.Yellow, [int]$Life = 10, [double]$VY = -0.18)
    if ($script:Particles.Count -gt 80) { $script:Particles.RemoveAt(0) }
    $script:Particles.Add([PSCustomObject]@{ X = $X; Y = $Y; VY = $VY; Text = $Text; Color = $Color; Life = $Life })
}

function Clear-Particles { $script:Particles.Clear() }

function Draw-Particles {
    for ($i = $script:Particles.Count - 1; $i -ge 0; $i--) {
        $p = $script:Particles[$i]
        Draw-Text ([int][Math]::Round($p.X)) ([int][Math]::Round($p.Y)) $p.Text $p.Color
        $p.Y += $p.VY
        $p.Life--
        if ($p.Life -le 0) { $script:Particles.RemoveAt($i) }
    }
}

function Flush-Frame {
    Draw-Particles
    $ox = 0; $oy = 0
    if ($script:ShakeFrames -gt 0) {
        $ox = ($script:ShakeFrames % 2) * 2 - 1
        $oy = if ($script:ShakeFrames % 3 -eq 0) { 1 } else { 0 }
        $script:ShakeFrames--
    }
    $frame = [TWRenderer]::BuildFrame($script:CharBuf, $script:ColorBuf, $script:ScreenW, $script:ScreenH, $ox, $oy, $script:C.Default)
    [Console]::Write($frame)
}

    $sb = [System.Text.StringBuilder]::new(16384)
    $lastColor = ""
    for ($y = 0; $y -lt $script:ScreenH; $y++) {
        [void]$sb.Append("`e[$($y + 1);1H")
        $sy = $y - $oy
        for ($x = 0; $x -lt $script:ScreenW; $x++) {
            $sx = $x - $ox
            if ($sx -ge 0 -and $sx -lt $script:ScreenW -and $sy -ge 0 -and $sy -lt $script:ScreenH) {
                $idx = $sy * $script:ScreenW + $sx
                $col = $script:ColorBuf[$idx]
                $ch  = $script:CharBuf[$idx]
            } else {
                $col = $script:C.Default
                $ch  = ' '
            }
            if ($col -ne $lastColor) {
                [void]$sb.Append($col)
                $lastColor = $col
            }
            [void]$sb.Append($ch)
        }
    }
    [void]$sb.Append("`e[0m")
    [Console]::Write($sb.ToString())
