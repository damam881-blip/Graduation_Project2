# Read-only prerequisite checker for project-specific extras.
# Does NOT install, uninstall, update, modify configuration, or delete files.

$ErrorActionPreference = 'SilentlyContinue'

function Report($name, $required, $found, $version, $guidance) {
  [PSCustomObject]@{
    Name      = $name
    Required  = $required
    Found     = $found
    Version   = $version
    Guidance  = $guidance
  }
}

$results = @()

# Python
$py = Get-Command python -ErrorAction SilentlyContinue
$pyVer = if ($py) { (& python --version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'Python 3.12 (AI service)' 'Required for local AI service' ([bool]$py) "$pyVer" 'Install Python 3.12.x from python.org, then create venv in networking-fundamentals/ai_service.'

# pip
$pipVer = if ($py) { (& python -m pip --version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'pip' 'Required for local AI service' ([bool]$pipVer) "$pipVer" 'Use python -m pip install -r ai_service/requirements.txt inside the venv.'

# Firebase CLI
$fb = Get-Command firebase -ErrorAction SilentlyContinue
$fbVer = if ($fb) { (& firebase --version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'Firebase CLI' 'Required for local Firebase emulators' ([bool]$fb) "$fbVer" 'Install with npm install -g firebase-tools; then run firebase emulators:start from networking-fundamentals/backend using existing firebase.json.'

# llama.cpp server (optional)
$llama = $env:LOCAL_LLM_SERVER_EXE
$llamaFound = $false; $llamaVer = ''
if ($llama -and (Test-Path $llama)) { $llamaFound = $true; $llamaVer = $llama }
$results += Report 'llama.cpp server (llama-server.exe)' 'Optional (required for local Qwen3 inference)' $llamaFound "$llamaVer" 'Set LOCAL_LLM_SERVER_EXE to llama-server.exe path. Needed only for full local LLM inference; app can use deterministic fallback when unavailable.'

# Qwen model
$model = $env:LOCAL_LLM_MODEL_PATH
$modelFound = $false; $modelInfo = ''
if ($model -and (Test-Path $model)) { $modelFound = $true; $sz = (Get-Item $model).Length; $modelInfo = "$model ($sz bytes)" }
$results += Report 'Qwen3 GGUF model' 'Optional (required for local Qwen3 inference)' $modelFound "$modelInfo" 'Download verified Qwen3-0.6B-Q4_K_M.gguf (or configured model), verify SHA-256, set LOCAL_LLM_MODEL_PATH.'

# Standard prerequisites (informational)
$git = Get-Command git -ErrorAction SilentlyContinue
$gitVer = if ($git) { (& git --version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'Git' 'Standard prerequisite (informational)' ([bool]$git) "$gitVer" 'Install Git for Windows if missing.'

$flutter = Get-Command flutter -ErrorAction SilentlyContinue
$flVer = if ($flutter) { (& flutter --version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'Flutter/Dart' 'Standard prerequisite (informational)' ([bool]$flutter) "$flVer" 'Install Flutter SDK; run flutter doctor.'

$node = Get-Command node -ErrorAction SilentlyContinue
$nodeVer = if ($node) { (& node --version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'Node.js/npm' 'Standard prerequisite (informational)' ([bool]$node) "$nodeVer" 'Install Node.js LTS for Firebase Functions/emulators tooling.'

$java = Get-Command java -ErrorAction SilentlyContinue
$javaVer = if ($java) { (& java -version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'Java (JDK)' 'Standard prerequisite (informational)' ([bool]$java) "$javaVer" 'Install JDK required by Android/Gradle toolchain.'

$adb = Get-Command adb -ErrorAction SilentlyContinue
$adbVer = if ($adb) { (& adb version 2>&1 | Select-Object -First 1) } else { '' }
$results += Report 'ADB (Android SDK platform-tools)' 'Standard prerequisite (informational)' ([bool]$adb) "$adbVer" 'Install Android SDK platform-tools; set ANDROID_HOME/SDK path.'

$results | Format-Table -AutoSize -Wrap
