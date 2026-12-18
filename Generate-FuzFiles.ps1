param(
    [string]$VoiceBaseFolder = $(if ($env:ROBO_VOICE_BASE) { $env:ROBO_VOICE_BASE } elseif ($env:LIBNASTY_OUTPUTS_ROOT) { Join-Path $env:LIBNASTY_OUTPUTS_ROOT "Radhorses\voice_staging" } else { Join-Path $PSScriptRoot "output" }),
    [string]$XwmaEncodeExe = $(if ($env:ROBO_XWMAENCODE_EXE) { $env:ROBO_XWMAENCODE_EXE } else { "" }),
    [string]$LipFuzerExe = $(if ($env:ROBO_LIPFUZER_EXE) { $env:ROBO_LIPFUZER_EXE } else { "" }),
    [int]$XwmBitrate = 32000,
    [bool]$SkipUpToDate = $true
)

if ([string]::IsNullOrWhiteSpace($XwmaEncodeExe)) { $XwmaEncodeExe = Join-Path $VoiceBaseFolder "xwmaencode.exe" }
if ([string]::IsNullOrWhiteSpace($LipFuzerExe))   { $LipFuzerExe = Join-Path $VoiceBaseFolder "LIPFuzer.exe" }

if (!(Test-Path $VoiceBaseFolder)) { Write-Error "Voice folder not found: $VoiceBaseFolder"; exit 1 }
if (!(Test-Path $XwmaEncodeExe))   { Write-Error "xwmaencode.exe not found at: $XwmaEncodeExe"; exit 1 }
if (!(Test-Path $LipFuzerExe))     { Write-Error "LIPFuzer.exe not found at: $LipFuzerExe"; exit 1 }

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
Write-Host "`nStep 2: Packing LIP + XWM -> FUZ" -ForegroundColor Cyan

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

$fuzCount = (Get-ChildItem -Path $VoiceBaseFolder -Filter *.fuz -Recurse -ErrorAction SilentlyContinue).Count
Write-Host "`nDone" -ForegroundColor Yellow
Write-Host "Total .fuz files present under $VoiceBaseFolder`: $fuzCount"

if ($failed.Count -gt 0) {
    Write-Host "`nWAV -> XWM failures:" -ForegroundColor Red
    $failed | ForEach-Object { Write-Host "  - $_" }
}
