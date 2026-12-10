param(
    [string]$HfSpaceUrl = "https://yisol-idm-vton.hf.space",
    [string]$HfToken = "",
    [int]$DenoiseSteps = 30,
    [int]$Seed = 42,
    [switch]$SplitPerAbi
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$mobileDir = Join-Path $repoRoot "mobile"

if (-not (Test-Path $mobileDir)) {
    Write-Error "Khong tim thay thu muc mobile tai: $mobileDir"
    exit 1
}

Write-Host "=== Building Standalone APK (No Backend Required) ===" -ForegroundColor Cyan
Write-Host "APP_MODE      : standalone"
Write-Host "HF_SPACE_URL  : $HfSpaceUrl"
Write-Host "HF_TOKEN      : $(if ($HfToken) { '*** (provided)' } else { '(anonymous ZeroGPU)' })"
Write-Host "DENOISE_STEPS : $DenoiseSteps"
Write-Host "SEED          : $Seed"
Write-Host ""

Push-Location $mobileDir
try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) {
        throw "flutter pub get that bai (exit code $LASTEXITCODE)"
    }

    $argsList = @(
        "build", "apk", "--release",
        "--dart-define=APP_MODE=standalone",
        "--dart-define=HF_SPACE_URL=$HfSpaceUrl",
        "--dart-define=HF_DENOISE_STEPS=$DenoiseSteps",
        "--dart-define=HF_SEED=$Seed"
    )

    if ($HfToken -and $HfToken.Trim().Length -gt 0) {
        $argsList += "--dart-define=HF_TOKEN=$($HfToken.Trim())"
    }

    if ($SplitPerAbi) {
        $argsList += "--split-per-abi"
    }

    & flutter @argsList
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build apk that bai (exit code $LASTEXITCODE)"
    }

    $apkDir = Join-Path $mobileDir "build\app\outputs\flutter-apk"
    Write-Host ""
    Write-Host "=== Build thanh cong! File APK san sang de cai dat: ===" -ForegroundColor Green
    Get-ChildItem -Path $apkDir -Filter "*.apk" | ForEach-Object {
        $sizeMb = [math]::Round($_.Length / 1MB, 2)
        Write-Host "  - $($_.FullName) ($sizeMb MB)" -ForegroundColor Yellow
    }
}
finally {
    Pop-Location
}
