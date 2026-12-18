param(
    [string]$FaceFXWrapperExe = $(if ($env:ROBO_FACEFX_EXE) { $env:ROBO_FACEFX_EXE } elseif ($env:LIBNASTY_FO4_ROOT) { Join-Path $env:LIBNASTY_FO4_ROOT "Tools\Audio\FaceFXWrapper.exe" } else { "D:\SteamLibrary\steamapps\common\Fallout 4\Tools\Audio\FaceFXWrapper.exe" }),
    [string]$FonixDataPath = $(if ($env:ROBO_FONIX_DATA) { $env:ROBO_FONIX_DATA } elseif ($env:LIBNASTY_FO4_ROOT) { Join-Path $env:LIBNASTY_FO4_ROOT "Data\Sound\Voice\Processing\FonixData.cdf" } else { "D:\SteamLibrary\steamapps\common\Fallout 4\Data\Sound\Voice\Processing\FonixData.cdf" }),
    [string]$VoiceBaseFolder = $(if ($env:ROBO_VOICE_BASE) { $env:ROBO_VOICE_BASE } elseif ($env:LIBNASTY_OUTPUTS_ROOT) { Join-Path $env:LIBNASTY_OUTPUTS_ROOT "Radhorses\voice_staging" } else { Join-Path $PSScriptRoot "output" }),
    [string]$DialoguePath = $(Join-Path $PSScriptRoot "dialogue.txt"),
    [string]$GameType = "Fallout4",
    [string]$Language = "USEnglish",
    [bool]$KeepResampledWav = $false
)

if (!(Test-Path $FaceFXWrapperExe)) { Write-Error "FaceFXWrapper.exe not found at: $FaceFXWrapperExe"; exit 1 }
if (!(Test-Path $FonixDataPath))    { Write-Error "FonixData.cdf not found at: $FonixDataPath"; exit 1 }
if (!(Test-Path $DialoguePath))     { Write-Error "dialogue.txt not found at: $DialoguePath"; exit 1 }

$lines = Get-Content -Path $DialoguePath | Where-Object { $_ -match '^[^|]+\|[^|]+\|.+$' } | ForEach-Object {
    $parts = $_.Split('|', 3)
    [PSCustomObject]@{
        FormID    = $parts[0].Trim()
        VoiceType = $parts[1].Trim()
        Text      = $parts[2].Trim()
    }
}

$total = $lines.Count
$i = 0
$failed = @()

foreach ($row in $lines) {
    $i++
    $wavName     = "$($row.FormID).wav"
    $text        = $row.Text
    $voiceFolder = Join-Path $VoiceBaseFolder $row.VoiceType

    $wavPath       = Join-Path $voiceFolder $wavName
    $lipPath       = [System.IO.Path]::ChangeExtension($wavPath, ".lip")
    $resampledPath = [System.IO.Path]::ChangeExtension($wavPath, ".resampled.wav")

    Write-Host "[$i/$total] ($($row.VoiceType)) $wavName" -ForegroundColor Cyan

    if (!(Test-Path $wavPath)) {
        Write-Warning "  Missing wav, skipping: $wavPath"
        $failed += "$($row.VoiceType)\$wavName"
        continue
    }

    & $FaceFXWrapperExe $GameType $Language $FonixDataPath $wavPath $resampledPath $lipPath $text

    if ($LASTEXITCODE -ne 0 -or !(Test-Path $lipPath)) {
        Write-Warning "  FAILED to generate lip for $wavName"
        $failed += "$($row.VoiceType)\$wavName"
    } else {
        Write-Host "  OK -> $(Split-Path $lipPath -Leaf)" -ForegroundColor Green
    }

    if (!$KeepResampledWav -and (Test-Path $resampledPath)) {
        Remove-Item $resampledPath -Force
    }
}

Write-Host "`nDone. $($total - $failed.Count)/$total succeeded." -ForegroundColor Yellow
if ($failed.Count -gt 0) {
    Write-Host "Failed lines:" -ForegroundColor Red
    $failed | ForEach-Object { Write-Host "  - $_" }
}
