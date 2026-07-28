<#
    Generate-FuzFiles.ps1
    Converts every .wav under a voice folder to .xwm, then runs LIPFuzer to pack
    each matching .lip + .xwm pair into a .fuz file.

    SETUP:
      1. Edit the CONFIG block below.
      2. xwmaencode.exe and LIPFuzer.exe are expected to sit directly in $VoiceBaseFolder
      3. Run:
        powershell -ExecutionPolicy Bypass -File .\Generate-FuzFiles.ps1

    Run this AFTER Generate-LipFiles.ps1 has produced .lip files next to the final wavs.
#>

# CONFIG
# Parent folder that contains each VoiceType subfolder (e.g. ...\NPCMCaptainZao, ...\PlayerVoiceMale01)
$VoiceBaseFolder = "D:\Modding\MO2\overwrite\Sound\Voice\TheYangtzeCaptain.esp"
$XwmaEncodeExe   = Join-Path $VoiceBaseFolder "xwmaencode.exe"
$LipFuzerExe     = Join-Path $VoiceBaseFolder "LIPFuzer.exe"
$XwmBitrate      = 32000   # matches the existing XWM.Bat (-b 32000)
$SkipUpToDate    = $true   # skip re-encoding a wav if its .xwm is already newer (faster reruns)

if (!(Test-Path $VoiceBaseFolder)) { Write-Error "Voice folder not found: $VoiceBaseFolder"; exit 1 }
if (!(Test-Path $XwmaEncodeExe))   { Write-Error "xwmaencode.exe not found at: $XwmaEncodeExe"; exit 1 }
if (!(Test-Path $LipFuzerExe))     { Write-Error "LIPFuzer.exe not found at: $LipFuzerExe"; exit 1 }

# Step 1: wav -> xwm
Write-Host "`nStep 1: Encoding WAV -> XWM" -ForegroundColor Cyan

$wavFiles = Get-ChildItem -Path $VoiceBaseFolder -Filter *.wav -Recurse
$total = $wavFiles.Count
$i = 0
$encoded = 0
$skipped = 0
$failed = @()

foreach ($wav in $wavFiles) {
    $i++
    $xwmPath = [System.IO.Path]::ChangeExtension($wav.FullName, ".xwm")

    if ($SkipUpToDate -and (Test-Path $xwmPath) -and (Get-Item $xwmPath).LastWriteTime -gt $wav.LastWriteTime) {
        $skipped++
        continue
    }

    Write-Host "[$i/$total] $($wav.Name)" -ForegroundColor Gray
    & $XwmaEncodeExe -b $XwmBitrate "$($wav.FullName)" "$xwmPath" | Out-Null

    if ($LASTEXITCODE -ne 0 -or !(Test-Path $xwmPath)) {
        Write-Warning "  FAILED to encode: $($wav.FullName)"
        $failed += $wav.FullName
    } else {
        $encoded++
    }
}

Write-Host "Encoded $encoded, skipped $skipped (already up to date), failed $($failed.Count)." -ForegroundColor Yellow

# Step 2: lip + xwm -> fuz
Write-Host "`nStep 2: Packing LIP + XWM -> FUZ" -ForegroundColor Cyan

# LIPFuzer operates on the current working directory (and recurses subfolders),
# same as when running "LipFuzer - XWM.bat" by hand from this folder.
Push-Location $VoiceBaseFolder
try {
    & $LipFuzerExe -a xwm
    $lipFuzerExit = $LASTEXITCODE
} finally {
    Pop-Location
}

if ($lipFuzerExit -ne 0) {
    Write-Warning "LIPFuzer exited with code $lipFuzerExit - check its output above for details."
} else {
    Write-Host "LIPFuzer completed." -ForegroundColor Green
}

# Summary
$fuzCount = (Get-ChildItem -Path $VoiceBaseFolder -Filter *.fuz -Recurse -ErrorAction SilentlyContinue).Count
Write-Host "`nDone" -ForegroundColor Yellow
Write-Host "Total .fuz files present under $VoiceBaseFolder`: $fuzCount"

if ($failed.Count -gt 0) {
    Write-Host "`nWAV -> XWM failures:" -ForegroundColor Red
    $failed | ForEach-Object { Write-Host "  - $_" }
}
