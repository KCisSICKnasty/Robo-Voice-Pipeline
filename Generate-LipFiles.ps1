<#
    Generate-LipFiles.ps1
    Batch-generates .lip files from .wav files using FaceFXWrapper.

    SETUP:
      1. Edit the CONFIG block below (paths to FaceFXWrapper.exe, FonixData.cdf, voice base folder).
      2. Point $DialoguePath at the cleaned dialogue.txt, produced by extract_dialogue.py, format:
             00007AA8_1|NPCMCaptainZao|Right behind you, sir.
             00007AB5_1|PlayerVoiceMale01|Let's move out.
         (FormID | VoiceType | Text)
         Each line's wav is expected at: $VoiceBaseFolder\<VoiceType>\<FormID>.wav
      3. Run:
        powershell -ExecutionPolicy Bypass -File .\Generate-LipFiles.ps1

    The script creates a temporary resampled wav per line, calls FaceFXWrapper, and
    deletes the resampled wav afterward (only the .lip and the original .wav remain).
#>

# CONFIG
# Path to FaceFXWrapper.exe and FonixData.cdf
$FaceFXWrapperExe  = "D:\SteamLibrary\steamapps\common\Fallout 4\Tools\Audio\FaceFXWrapper.exe"
$FonixDataPath     = "D:\SteamLibrary\steamapps\common\Fallout 4\Data\Sound\Voice\Processing\FonixData.cdf"
# Parent folder that contains each VoiceType subfolder (e.g. ...\NPCMCaptainZao, ...\PlayerVoiceMale01)
$VoiceBaseFolder   = "D:\Modding\MO2\overwrite\Sound\Voice\TheYangtzeCaptain.esp"
$DialoguePath      = Join-Path $PSScriptRoot "dialogue.txt"
$GameType          = "Fallout4"   # try "Skyrim" instead if you hit "Failed to map CK executable into memory"
$Language          = "USEnglish"
$KeepResampledWav  = $false       # set $true if you want to keep the intermediate resampled wavs

if (!(Test-Path $FaceFXWrapperExe)) { Write-Error "FaceFXWrapper.exe not found at: $FaceFXWrapperExe"; exit 1 }
if (!(Test-Path $FonixDataPath))    { Write-Error "FonixData.cdf not found at: $FonixDataPath"; exit 1 }
if (!(Test-Path $DialoguePath))     { Write-Error "dialogue.txt not found at: $DialoguePath"; exit 1 }

# Parse "FormID|VoiceType|Text" lines into objects, skipping blanks/malformed lines
$lines = Get-Content -Path $DialoguePath | Where-Object { $_ -match '^[^|]+\|[^|]+\|.+$' } | ForEach-Object {
    $parts = $_.Split('|', 3)   # limit to 3 so any '|' inside the text itself won't break parsing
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

# Summary
Write-Host "`nDone. $($total - $failed.Count)/$total succeeded." -ForegroundColor Yellow
if ($failed.Count -gt 0) {
    Write-Host "Failed lines:" -ForegroundColor Red
    $failed | ForEach-Object { Write-Host "  - $_" }
}
