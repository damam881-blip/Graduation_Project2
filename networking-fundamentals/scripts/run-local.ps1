param(
  [string]$DeviceId = "",
  [switch]$SkipModel,
  [switch]$SkipFlutterRun
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$app = Join-Path $root 'networking-fundamentals'
$ai = Join-Path $app 'ai_service'
$backend = Join-Path $app 'backend'
$functions = Join-Path $backend 'functions'

function Write-Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }

# Load ai_service .env (simple KEY=VALUE)
$aiEnv = @{}
$envFile = Join-Path $ai '.env'
if (Test-Path $envFile) {
  Get-Content $envFile | ForEach-Object {
    if ($_ -match '^\s*#' -or $_ -notmatch '=') { return }
    $k,$v = $_ -split '=',2
    $aiEnv[$k.Trim()] = $v.Trim()
  }
}

Write-Step "Checking ports (8080,8088,8090/8092,9099,5001)"
foreach ($port in @(8080,5001,8088,9099)) {
  $conn = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
  if ($conn) { Write-Host "Port $port is already LISTENING (pid $($conn[0].OwningProcess)). Stop it or reuse it." -ForegroundColor Yellow }
}

if (-not $SkipModel) {
  $llama = $aiEnv['LOCAL_LLM_SERVER_EXE']
  $model = $aiEnv['LOCAL_LLM_MODEL_PATH']
  if ($llama -and $model -and (Test-Path $llama) -and (Test-Path $model)) {
    Write-Step "Starting llama.cpp server (8088)"
    $args = "-m `"$model`" --host 127.0.0.1 --port 8088"
    Start-Process -FilePath $llama -ArgumentList $args -WorkingDirectory (Split-Path $llama) -WindowStyle Minimized
    Write-Host "Started llama-server. Health: http://127.0.0.1:8088/health"
  } else {
    Write-Host "Skipping llama-server (LOCAL_LLM_SERVER_EXE / LOCAL_LLM_MODEL_PATH not set or missing). AI may use fallback if enabled." -ForegroundColor Yellow
  }
}

Write-Step "Starting AI service (8090 default)"
$py = Join-Path $ai '.venv\Scripts\python.exe'
if (-not (Test-Path $py)) { $py = 'python' }
Start-Process -FilePath $py -ArgumentList 'main.py' -WorkingDirectory $ai -WindowStyle Minimized
Write-Host "Started AI service. Health: http://127.0.0.1:8090/health/ready (or configured port)"

Write-Step "Starting Firebase emulators (auth/firestore/functions)"
# Pass AI service config to functions emulator process
$emuCmd = "`$env:AI_SERVICE_URL='http://127.0.0.1:8090'; `$env:AI_INTERNAL_TOKEN='local-dev-internal-token'; firebase emulators:start --only auth,firestore,functions"
Start-Process -FilePath "powershell" -ArgumentList "-NoExit","-Command",$emuCmd -WorkingDirectory $backend
Write-Host "Firebase emulator window started (keep it open). UI: http://127.0.0.1:4000"

Write-Step "Content import reminder (fresh emulator only)"
Write-Host "If Firestore emulator is empty, run in another shell:"
Write-Host "  cd $functions"
Write-Host "  `$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8080'; node scripts/import-content.cjs stage --version v004"
Write-Host "  `$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8080'; node scripts/import-content.cjs publish --version v004"

Write-Step "ADB reverse for physical device"
if (Get-Command adb -ErrorAction SilentlyContinue) {
  $adbArgs = @()
  if ($DeviceId) { $adbArgs += @('-s', $DeviceId) }
  & adb @adbArgs reverse tcp:9099 tcp:9099 | Out-Host
  & adb @adbArgs reverse tcp:8080 tcp:8080 | Out-Host
  & adb @adbArgs reverse tcp:5001 tcp:5001 | Out-Host
  & adb @adbArgs reverse --list | Out-Host
} else {
  Write-Host "adb not found; configure reverse manually." -ForegroundColor Yellow
}

if (-not $SkipFlutterRun) {
  Write-Step "Flutter run command (physical device)"
  $dev = if ($DeviceId) { "-d $DeviceId " } else { "" }
  Write-Host "cd $app\mobile"
  Write-Host "flutter run $dev--dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false"
}