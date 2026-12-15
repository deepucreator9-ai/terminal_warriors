$script:SavePath = Join-Path (Split-Path $PSScriptRoot -Parent) 'Data\save.json'

function Get-SaveData {
    if (Test-Path $script:SavePath) {
        try {
            return (Get-Content $script:SavePath -Raw | ConvertFrom-Json)
        } catch {}
    }
    return [PSCustomObject]@{
        HighScore  = 0
        BestFloor  = 0
        TotalRuns  = 0
        TotalKills = 0
    }
}

function Update-SaveData {
    param([int]$Score, [int]$Floor, [int]$Kills)
    $data = Get-SaveData
    $data.TotalRuns  = [int]$data.TotalRuns + 1
    $data.TotalKills = [int]$data.TotalKills + $Kills
    if ($Score -gt [int]$data.HighScore) { $data.HighScore = $Score }
    if ($Floor -gt [int]$data.BestFloor) { $data.BestFloor = $Floor }
    try {
        $dir = Split-Path $script:SavePath -Parent
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $data | ConvertTo-Json | Set-Content $script:SavePath -Encoding UTF8
    } catch {}
    return $data
}