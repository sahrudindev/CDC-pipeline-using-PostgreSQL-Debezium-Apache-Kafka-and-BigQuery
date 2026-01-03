# ============================================================================
# 🚀 CDC Pipeline - Panduan Menjalankan Lengkap
# ============================================================================
# Dokumen ini berisi langkah-langkah untuk menjalankan seluruh pipeline
# dari Phase 1 sampai Phase 4
# ============================================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   🚀 CDC Pipeline - Setup & Verification Script" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# ============================================================================
# PHASE 1: Infrastructure Check
# ============================================================================
Write-Host "📦 PHASE 1: Checking Infrastructure..." -ForegroundColor Yellow
Write-Host "------------------------------------------------------------" -ForegroundColor Gray

# Check Docker
Write-Host "   Checking Docker..." -ForegroundColor Gray
$dockerVersion = docker --version 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "   ✅ Docker: $dockerVersion" -ForegroundColor Green
} else {
    Write-Host "   ❌ Docker not found! Please install Docker Desktop first." -ForegroundColor Red
    Write-Host "   📥 Download: https://www.docker.com/products/docker-desktop/" -ForegroundColor Yellow
    exit 1
}

# Check Docker Compose
$composeVersion = docker-compose --version 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "   ✅ Docker Compose: $composeVersion" -ForegroundColor Green
} else {
    Write-Host "   ❌ Docker Compose not found!" -ForegroundColor Red
    exit 1
}

# Check if Docker is running
$dockerInfo = docker info 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "   ❌ Docker is not running! Please start Docker Desktop." -ForegroundColor Red
    exit 1
}
Write-Host "   ✅ Docker is running" -ForegroundColor Green

# Check Python
$pythonVersion = python --version 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "   ✅ Python: $pythonVersion" -ForegroundColor Green
} else {
    Write-Host "   ❌ Python not found! Please install Python 3.8+" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "✅ All prerequisites met!" -ForegroundColor Green
Write-Host ""

# ============================================================================
# Start Infrastructure
# ============================================================================
Write-Host "🐳 Starting Docker Infrastructure..." -ForegroundColor Yellow
Write-Host "   This may take 3-5 minutes on first run (downloading images)..." -ForegroundColor Gray
Write-Host "------------------------------------------------------------" -ForegroundColor Gray

# Build and start
docker-compose up -d --build

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Failed to start infrastructure!" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "⏳ Waiting for services to be healthy..." -ForegroundColor Yellow

# Wait for services
$maxWait = 120
$waited = 0
$allHealthy = $false

while (-not $allHealthy -and $waited -lt $maxWait) {
    Start-Sleep -Seconds 5
    $waited += 5
    
    # Check Kafka Connect (last service to be ready)
    try {
        $response = Invoke-RestMethod -Uri "http://localhost:8083/connectors" -Method Get -ErrorAction Stop
        $allHealthy = $true
    } catch {
        Write-Host "   ⏳ Waiting... ($waited seconds)" -ForegroundColor Gray
    }
}

if ($allHealthy) {
    Write-Host "✅ All services are healthy!" -ForegroundColor Green
} else {
    Write-Host "⚠️  Some services may still be starting. Check with: docker-compose ps" -ForegroundColor Yellow
}

# Show service status
Write-Host ""
Write-Host "📊 Service Status:" -ForegroundColor Cyan
docker-compose ps

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   ✅ PHASE 1 COMPLETE - Infrastructure Running!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "📝 Next Steps:" -ForegroundColor Yellow
Write-Host "   1. Install Python dependencies: pip install -r requirements.txt" -ForegroundColor White
Write-Host "   2. Run register_debezium.ps1 to setup CDC connector" -ForegroundColor White
Write-Host "   3. Run mock_transactions.py to generate test data" -ForegroundColor White
Write-Host ""
