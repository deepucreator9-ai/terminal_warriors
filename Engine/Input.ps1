if (-not ("TWInput" -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class TWInput {
    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);
    public static bool IsDown(int vKey) {
        return (GetAsyncKeyState(vKey) & 0x8000) != 0;
    }
}
"@
}

$script:KeyMap = @{
    W      = 0x57
    A      = 0x41
    S      = 0x53
    D      = 0x44
    Up     = 0x26
    Down   = 0x28
    Left   = 0x25
    Right  = 0x27
    Space  = 0x20
    Enter  = 0x0D
    Escape = 0x1B
    E      = 0x45
    Q      = 0x51
    Tab    = 0x09
    M      = 0x4D
    P      = 0x50
    R      = 0x52
}

$script:CurKeys  = @{}
$script:PrevKeys = @{}
foreach ($k in $script:KeyMap.Keys) {
    $script:CurKeys[$k]  = $false
    $script:PrevKeys[$k] = $false
}

function Update-InputState {
    # Drain console input buffer so keypresses never leak to shell on exit
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    foreach ($k in $script:KeyMap.Keys) {
        $script:PrevKeys[$k] = $script:CurKeys[$k]
        $script:CurKeys[$k]  = [TWInput]::IsDown($script:KeyMap[$k])
    }
}

function Test-KeyDown {
    param([string]$Name)
    return [bool]$script:CurKeys[$Name]
}

function Test-KeyPressed {
    param([string]$Name)
    return ([bool]$script:CurKeys[$Name] -and -not [bool]$script:PrevKeys[$Name])
}

function Clear-InputQueue {
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    foreach ($k in $script:KeyMap.Keys) {
        $down = [TWInput]::IsDown($script:KeyMap[$k])
        $script:CurKeys[$k]  = $down
        $script:PrevKeys[$k] = $down
    }
}

function Get-MenuKey {
    if (-not [Console]::KeyAvailable) { return $null }
    $k = [Console]::ReadKey($true)
    switch ($k.Key) {
        'UpArrow'    { return 'Up' }
        'W'          { return 'Up' }
        'DownArrow'  { return 'Down' }
        'S'          { return 'Down' }
        'LeftArrow'  { return 'Left' }
        'A'          { return 'Left' }
        'RightArrow' { return 'Right' }
        'D'          { return 'Right' }
        'Spacebar'   { return 'Space' }
        'Enter'      { return 'Enter' }
        'Escape'     { return 'Escape' }
        'Q'          { return 'Q' }
        'R'          { return 'R' }
        'M'          { return 'M' }
        default      { return $k.Key.ToString() }
    }
}