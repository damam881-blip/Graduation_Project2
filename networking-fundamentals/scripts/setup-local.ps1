param(
  [switch]$SkipFlutter,
  [switch]$SkipPython,
  [switch]$SkipNode
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$app = Join-Path $root 'networking-fundamentals'

function Write-Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Test-Cmd($name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

Write-Step "Checking prerequisites"
$missing = @()
foreach ($cmd in @('git','node','npm','java','python','flutter','firebase','adb')) {
  if (-not (Test-Cmd $cmd)) { $missing += $cmd }
}
if ($missing.Count -gt 0) {
  Write-Host "Missing required commands: $($missing -join ', ')" -ForegroundColor Yellow
  Write-Host "Install missing tools, then re-run. See networking-fundamentals/RUN_LOCAL.md for versions/links."
}

if ((Test-Cmd node)) { Write-Host "node: $((node --version) 2>&1)" }
if ((Test-Cmd npm))  { Write-Host "npm: $((npm --version) 2>&1)" }
if ((Test-Cmd python)) { Write-Host "python: $((python --version) 2>&1)" }
if ((Test-Cmd flutter)) { Write-Host "flutter: $((flutter --version) 2>&1 | Select-Object -First 1)" }
if ((Test-Cmd firebase)) { Write-Host "firebase: $((firebase --version) 2>&1 | Select-Object -First 1)" }
if ((Test-Cmd java)) { Write-Host "java: $((java -version) 2>&1 | Select-Object -First 1)" }
if ((Test-Cmd adb)) { Write-Host "adb: $((adb version 2>&1 | Select-Object -First 1))" }

if (-not $SkipNode) {
  Write-Step "Installing backend Functions dependencies (npm ci)"
  Push-Location (Join-Path $app 'backend/functions')
  npm ci
  npm run build
  Pop-Location
}

if (-not $SkipPython) {
  Write-Step "Preparing Python AI service venv"
  $ai = Join-Path $app 'ai_service'
  $venv = Join-Path $ai '.venv'
  if (-not (Test-Path $venv)) { python -m venv $venv }
  $py = Join-Path $venv 'Scripts/python.exe'
  & $py -m pip install --upgrade pip
  & $py -m pip install -r (Join-Path $ai 'requirements.txt')
  $envFile = Join-Path $ai '.env'
  if (-not (Test-Path $envFile) -and (Test-Path (Join-Path $ai '.env.example'))) {
    Copy-Item (Join-Path $ai '.env.example') $envFile
    Write-Host "Created ai_service/.env from .env.example (review values)."
  }
}

if (-not $SkipFlutter) {
  Write-Step "Installing Flutter dependencies"
  Push-Location (Join-Path $app 'mobile')
  flutter pub get
  Pop-Location
}

Write-Step "Local config checks"
$backendEnv = Join-Path $app 'backend/.env'
if (-not (Test-Path $backendEnv) -and (Test-Path (Join-Path $app 'backend/.env.example'))) {
  Copy-Item (Join-Path $app 'backend/.env.example') $backendEnv
  Write-Host "Created backend/.env from .env.example (review values)."
}

Write-Step "Model/runtime reminder"
Write-Host "Qwen GGUF model and llama.cpp are NOT included. See RUN_LOCAL.md for verified download/checksum instructions."
Write-Host "If model/runtime are missing, AI service can still start in fallback mode when configured."

Write-Step "Setup complete (idempotent). Next: run-local.ps1"