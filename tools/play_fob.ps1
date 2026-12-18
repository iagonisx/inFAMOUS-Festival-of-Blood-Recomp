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
        # Patch WWSJOB_PM_EA (0x008E5B00 -> 0x0092D900 for NPUA80657) and About URL in a local copy
        $bytes = [System.IO.File]::ReadAllBytes($baseExe)
        for ($i = 0; $i -le $bytes.Length - 4; $i++) {
            if ($bytes[$i] -eq 0x00 -and $bytes[$i+1] -eq 0x5B -and $bytes[$i+2] -eq 0x8E -and $bytes[$i+3] -eq 0x00) {
                $bytes[$i+1] = 0xD9; $bytes[$i+2] = 0x92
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
$env:PS3_NATIVE_JOBS             = "1"
$env:PS3_NATIVE_CULL             = "1"
$env:PS3_NATIVE_ANIM             = "0"
$env:PS3_PC_J204                 = "0"
$env:PS3_D                       = "0"
$env:PS3_D_TICK                  = "0"
$env:PS3RECOMP_ENG_GPU_LIGHT     = "07000B80:07384B80"
$env:PS3RECOMP_ENG_GPU_SSAO      = "0F800000"

$env:GCM_SEMA_ACQUIRE            = "1"
$env:GCM_SEMA_ACQUIRE_MS         = "200"
$env:GCM_PARK_GRACE_MS           = "1000"
$env:PS3RECOMP_VK_WINDOW         = "1"
$env:PS3RECOMP_VK_GUEST_PROGRAMS = "1"
$env:SDL_GAMECONTROLLER_USE_BUTTON_LABELS = "0"
$env:SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS = "1"
$env:PS3_VERBOSE                 = if ($VerboseLog) { "1" } else { "0" }

$defaults = "PS3RECOMP_FPS_CAP=$Fps;PS3_AUDIO_VOLUME=$Volume;PS3RECOMP_RENDER_SCALE=1.0;PS3RECOMP_SOFT_SHADOWS=2;PS3RECOMP_SSAO=2"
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
