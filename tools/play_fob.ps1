# Launch the native Windows static recompilation of inFAMOUS: Festival of Blood (NPUA80657).
# Usage:
#   tools\play_fob.ps1 [-Fullscreen] [-Fps 60] [-Volume 100] [-VerboseLog]
param(
    [switch]$Fullscreen,
    [int]$Fps = 60,
    [int]$Volume = 100,
    [switch]$VerboseLog
)

$ErrorActionPreference = "Stop"
$root    = Split-Path -Parent $PSScriptRoot
$baseExe = Join-Path $root "work\port\build\Infamous2Recomp.exe"
$exe     = Join-Path $root "work\port\build\FestivalOfBloodRecomp.exe"
$dll     = Join-Path $root "work\port\build\Infamous2Game.dll"
$elf     = Join-Path $root "work\EBOOT.elf"

if (-not (Test-Path -LiteralPath $exe)) {
    if (Test-Path -LiteralPath $baseExe) {
        # Patch NPUA80657 EAs (WWSJOB_PM_EA + 5 SSAO datamod EAs) and About URL in a local copy
        $bytes = [System.IO.File]::ReadAllBytes($baseExe)
        $u32Patches = @(
            @(0x008E5B00, 0x0092D900),  # WWSJOB_PM_EA
            @(0x0087D500, 0x008C5500),  # SSAO_DM_DEPTH
            @(0x0087F880, 0x008C7880),  # SSAO_DM_AO
            @(0x0087D880, 0x008C5880),  # SSAO_DM_BLUR_H
            @(0x0087E480, 0x008C6480),  # SSAO_DM_BLUR_V
            @(0x0087EC80, 0x008C6C80)   # SSAO_DM_UPSAMPLE
        )
        foreach ($pair in $u32Patches) {
            $o = [BitConverter]::GetBytes([uint32]$pair[0])
            $n = [BitConverter]::GetBytes([uint32]$pair[1])
            for ($i = 0; $i -le $bytes.Length - 4; $i++) {
                if ($bytes[$i] -eq $o[0] -and $bytes[$i+1] -eq $o[1] -and $bytes[$i+2] -eq $o[2] -and $bytes[$i+3] -eq $o[3]) {
                    $bytes[$i] = $n[0]; $bytes[$i+1] = $n[1]; $bytes[$i+2] = $n[2]; $bytes[$i+3] = $n[3]
                }
            }
        }
        $oldUrl = [System.Text.Encoding]::ASCII.GetBytes("https://github.com/SamiEnazi/infamous2-port")
        $newUrl = [System.Text.Encoding]::ASCII.GetBytes("https://github.com/iagonisx")
        for ($i = 0; $i -le $bytes.Length - $oldUrl.Length; $i++) {
            $match = $true
            for ($j = 0; $j -lt $oldUrl.Length; $j++) {
                if ($bytes[$i + $j] -ne $oldUrl[$j]) { $match = $false; break }
            }
            if ($match) {
                for ($j = 0; $j -lt $oldUrl.Length; $j++) {
                    $bytes[$i + $j] = if ($j -lt $newUrl.Length) { $newUrl[$j] } else { 0 }
                }
                break
            }
        }
        [System.IO.File]::WriteAllBytes($exe, $bytes)
    } else {
        throw "Engine executable not found: $baseExe"
    }
}
if (-not (Test-Path -LiteralPath $dll)) { throw "Compiled game module not found: $dll" }
if (-not (Test-Path -LiteralPath $elf)) { throw "Decrypted ELF not found: $elf" }

$devFlash = "H:\Emulation\storage\rpcs3\dev_flash"
if (-not (Test-Path -LiteralPath $devFlash)) {
    $alt = Join-Path $root "work\dev_flash"
    if (Test-Path -LiteralPath $alt) { $devFlash = $alt }
}

$sessionDir = Join-Path $root ("play\" + (Get-Date -Format "yyyy-MM-dd_HH-mm-ss"))
New-Item -ItemType Directory -Force $sessionDir | Out-Null
New-Item -ItemType Directory -Force (Join-Path $root "game\gamedata") | Out-Null
New-Item -ItemType Directory -Force (Join-Path $root "work\shader_cache") | Out-Null

# Fix F2 menu saving "brazilian(fob)" instead of "brazilian" in settings.ini
$settingsIni = Join-Path $root "settings.ini"
if (Test-Path -LiteralPath $settingsIni) {
    $cfg = Get-Content -LiteralPath $settingsIni -Raw
    if ($cfg -match '\(fob\)') {
        $cfg = $cfg -replace '\(fob\)', ''
        Set-Content -LiteralPath $settingsIni -Value $cfg -NoNewline
    }
    # Sync Festival of Blood's (fob).psarc voice/text archives with the chosen language (with .orig backups)
    $voiceLang = if ($cfg -match 'PS3_VOICE_LANG=(\w+)') { $Matches[1].ToLower() } else { "brazilian" }
    $textLang  = if ($cfg -match 'PS3_TEXT_LANG=(\w+)')  { $Matches[1].ToLower() } else { "brazilian" }
    foreach ($psarcDir in @(
        (Join-Path $root "game\disc\PS3_GAME\USRDIR\cache_fob\psarc"),
        (Join-Path $root "game\dev_hdd0\game\NPUA80657_INSTALL\USRDIR\cache_fob\psarc")
    )) {
        if (-not (Test-Path -LiteralPath $psarcDir)) { continue }
        # Voice: english(fob).psarc
        $enV = Join-Path $psarcDir "english(fob).psarc"
        $enVOrig = "$enV.orig"
        $tgtV = Join-Path $psarcDir "$voiceLang(fob).psarc"
        if ((Test-Path -LiteralPath $enV) -and -not (Test-Path -LiteralPath $enVOrig)) {
            Copy-Item -LiteralPath $enV -Destination $enVOrig -Force
        }
        if ($voiceLang -eq "english" -and (Test-Path -LiteralPath $enVOrig)) {
            if ((Get-Item $enV).Length -ne (Get-Item $enVOrig).Length) { Copy-Item -LiteralPath $enVOrig -Destination $enV -Force }
        } elseif ((Test-Path -LiteralPath $tgtV) -and (Test-Path -LiteralPath $enV)) {
            if ((Get-Item $enV).Length -ne (Get-Item $tgtV).Length) { Copy-Item -LiteralPath $tgtV -Destination $enV -Force }
        }
        # Text/subtitles: english(fob)_text.psarc
        $enT = Join-Path $psarcDir "english(fob)_text.psarc"
        $enTOrig = "$enT.orig"
        $tgtT = Join-Path $psarcDir "$textLang(fob)_text.psarc"
        if ((Test-Path -LiteralPath $enT) -and -not (Test-Path -LiteralPath $enTOrig)) {
            Copy-Item -LiteralPath $enT -Destination $enTOrig -Force
        }
        if ($textLang -eq "english" -and (Test-Path -LiteralPath $enTOrig)) {
            if ((Get-Item $enT).Length -ne (Get-Item $enTOrig).Length) { Copy-Item -LiteralPath $enTOrig -Destination $enT -Force }
        } elseif ((Test-Path -LiteralPath $tgtT) -and (Test-Path -LiteralPath $enT)) {
            if ((Get-Item $enT).Length -ne (Get-Item $tgtT).Length) { Copy-Item -LiteralPath $tgtT -Destination $enT -Force }
        }
    }
}

$env:PS3_VFS_ROOT                = Join-Path $root "game\disc"
$env:PS3_HDD0_ROOT               = Join-Path $root "game\dev_hdd0"
$env:PS3_DEV_FLASH               = $devFlash
$env:PS3_GAMEDATA_ROOT           = Join-Path $root "game\gamedata"
$env:PS3_TITLE                   = "inFAMOUS: Festival of Blood"
$env:PS3_OVERLAY_INI             = $settingsIni
$env:PS3_SHADER_CACHE_DIR        = Join-Path $root "work\shader_cache"
$env:PS3_INPUT_MAP               = Join-Path $root "input.toml"

# Native SPU job runner + verified FoB culling (208/209/210) + GPU deferred lighting (219) & GPU SSAO (226)
# Both GPU_LIGHT and GPU_SSAO must be enabled to skip slow GPU->CPU readbacks and hit 60 FPS;
# SSAO strength defaults to 0 so gameplay lighting stays bright (adjustable live in F2 > Lighting).
$env:PS3_NATIVE_JOBS             = "1"
$env:PS3_NATIVE_CULL             = "1"
$env:PS3_NATIVE_ANIM             = "0"
$env:PS3_PC_J204                 = "0"
$env:PS3_D                       = "0"
$env:PS3_D_TICK                  = "0"
$env:PS3RECOMP_ENG_GPU_LIGHT     = "0703D780:073C1780"
# Use 0F800001 so gpu_ssao skips the slow SPU SSAO + GPU->CPU readback (60 FPS),
# while the game samples the white-filled (0xFF) AO VRAM at 0x0F800000 (full brightness, no dark SSAO bug)
$env:PS3RECOMP_ENG_GPU_SSAO      = "0F800001"

$env:GCM_SEMA_ACQUIRE            = "1"
$env:GCM_SEMA_ACQUIRE_MS         = "200"
$env:GCM_PARK_GRACE_MS           = "1000"
$env:PS3RECOMP_VK_WINDOW         = "1"
$env:PS3RECOMP_VK_GUEST_PROGRAMS = "1"
$env:SDL_GAMECONTROLLER_USE_BUTTON_LABELS = "0"
$env:SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS = "1"
$env:PS3_VERBOSE                 = if ($VerboseLog) { "1" } else { "0" }

$defaults = "PS3RECOMP_FPS_CAP=$Fps;PS3_AUDIO_VOLUME=$Volume;PS3RECOMP_RENDER_SCALE=1.0;PS3RECOMP_SOFT_SHADOWS=2;PS3RECOMP_SSAO=1;PS3RECOMP_SSAO_STRENGTH=0;PS3RECOMP_TONE_SHADOWS=0;PS3RECOMP_TONE_MIDTONES=0;PS3RECOMP_TONE_HIGHLIGHTS=0;PS3RECOMP_FX_GLOW=1"
if ($Fullscreen) { $defaults += ";PS3RECOMP_VK_FULLSCREEN=1" }
$env:PS3_OVERLAY_DEFAULTS = $defaults

Write-Host "Starting inFAMOUS: Festival of Blood (NPUA80657)..." -ForegroundColor Cyan
Write-Host "  F1 = FPS HUD | F2 = Settings Menu | Alt+Enter / F11 = Fullscreen"
Write-Host "  Logs: $sessionDir"

$stdoutLog = Join-Path $sessionDir "stdout.log"
$stderrLog = Join-Path $sessionDir "stderr.log"

$p = Start-Process -FilePath $exe `
    -ArgumentList "`"$elf`"" `
    -WorkingDirectory (Join-Path $root "work\port\build") `
    -RedirectStandardOutput $stdoutLog `
    -RedirectStandardError $stderrLog `
    -NoNewWindow `
    -PassThru `
    -Wait

exit $p.ExitCode
