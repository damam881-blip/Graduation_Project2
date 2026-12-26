$ErrorActionPreference = 'Continue'
function Check($name, $url) {
  try {
    $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 5
    Write-Host "[OK] $name ($url) status=$($r.StatusCode)"
  } catch {
    Write-Host "[FAIL] $name ($url) $($_.Exception.Message)" -ForegroundColor Yellow
  }
}
Write-Host "Verifying local services..."
Check "Firebase Auth emulator" "http://127.0.0.1:9099"
Check "Firestore emulator" "http://127.0.0.1:8080"
Check "Functions health" "http://127.0.0.1:5001/demo-networking-p1/us-central1/health"
Check "AI service ready" "http://127.0.0.1:8090/health/ready"
Check "llama.cpp health (optional)" "http://127.0.0.1:8088/health"