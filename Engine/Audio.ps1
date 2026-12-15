$script:AudioQueue    = $null
$script:AudioState    = $null
$script:AudioRunspace = $null
$script:AudioWorker   = $null
$script:AudioHandle   = $null
$script:LastSfxMs     = @{}

$script:SfxBank = @{
    Move      = @( @(320, 18) )
    Select    = @( @(560, 28), @(780, 35) )
    Shoot     = @( @(680, 16) )
    Shotgun   = @( @(260, 22), @(170, 28) )
    Rail      = @( @(980, 22), @(620, 28) )
    Plasma    = @( @(240, 30), @(420, 25) )
    Dash      = @( @(520, 18), @(860, 25) )
    Hit       = @( @(220, 20) )
    Kill      = @( @(320, 22), @(520, 28) )
    Explode   = @( @(150, 35), @(105, 45) )
    Crate     = @( @(340, 20), @(240, 25) )
    Pickup    = @( @(740, 22), @(1080, 35) )
    Buy       = @( @(660, 30), @(880, 30), @(1180, 45) )
    DoorOpen  = @( @(440, 35), @(660, 45), @(880, 55) )
    Hurt      = @( @(180, 45), @(115, 65) )
    BossRoar  = @( @(160, 70), @(130, 80), @(105, 110) )
    Portal    = @( @(523, 45), @(659, 45), @(784, 45), @(1046, 90) )
    GameOver  = @( @(392, 80), @(330, 80), @(262, 160) )
}

function Initialize-Audio {
    $script:AudioQueue = [System.Collections.Concurrent.ConcurrentQueue[object]]::new()
    $script:AudioState = [hashtable]::Synchronized(@{ Running = $true; Muted = $false })
    $script:AudioRunspace = [runspacefactory]::CreateRunspace()
    $script:AudioRunspace.Open()
    $script:AudioRunspace.SessionStateProxy.SetVariable('AudioQueue', $script:AudioQueue)
    $script:AudioRunspace.SessionStateProxy.SetVariable('AudioState', $script:AudioState)

    $script:AudioWorker = [powershell]::Create()
    $script:AudioWorker.Runspace = $script:AudioRunspace
    [void]$script:AudioWorker.AddScript({
        while ($AudioState.Running) {
            $seq = $null
            if ($AudioQueue.TryDequeue([ref]$seq)) {
                if (-not $AudioState.Muted) {
                    foreach ($n in $seq) {
                        try { [Console]::Beep([int]$n[0], [int]$n[1]) } catch {}
                    }
                }
            } else {
                Start-Sleep -Milliseconds 12
            }
        }
    })
    $script:AudioHandle = $script:AudioWorker.BeginInvoke()
}

function Play-Sfx {
    param([string]$Name)
    if ($null -eq $script:AudioQueue -or $script:AudioState.Muted) { return }
    if (-not $script:SfxBank.ContainsKey($Name)) { return }
    $now = [Environment]::TickCount64
    if ($script:LastSfxMs.ContainsKey($Name) -and ($now - $script:LastSfxMs[$Name]) -lt 65) { return }
    if ($script:AudioQueue.Count -lt 2) {
        $script:LastSfxMs[$Name] = $now
        $script:AudioQueue.Enqueue($script:SfxBank[$Name])
    }
}

function Toggle-Mute {
    if ($null -ne $script:AudioState) {
        $script:AudioState.Muted = -not $script:AudioState.Muted
        return $script:AudioState.Muted
    }
    return $true
}

function Get-IsMuted {
    if ($null -ne $script:AudioState) { return $script:AudioState.Muted }
    return $true
}

function Stop-Audio {
    if ($null -ne $script:AudioState) { $script:AudioState.Running = $false }
    if ($null -ne $script:AudioWorker) {
        try { Start-Sleep -Milliseconds 25; $script:AudioWorker.Dispose() } catch {}
    }
    if ($null -ne $script:AudioRunspace) {
        try { $script:AudioRunspace.Close(); $script:AudioRunspace.Dispose() } catch {}
    }
}