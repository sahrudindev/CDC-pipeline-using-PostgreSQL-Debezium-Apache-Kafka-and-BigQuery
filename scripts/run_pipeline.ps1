# ============================================================================
# 🎯 COMPLETE PIPELINE RUNNER
# ============================================================================
# Menjalankan seluruh pipeline dari Phase 1 sampai Phase 3
# (Phase 4 membutuhkan GCP credentials)
# ============================================================================

param(
    [switch]$SkipBuild,
    [int]$TransactionDuration = 60  # Seconds to run mock transactions
)

$ErrorActionPreference = "Stop"

function Write-Step {
    param([string]$Message, [string]$Color = "Cyan")
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor $Color
    Write-Host "   $Message" -ForegroundColor $Color
    Write-Host "============================================================" -ForegroundColor $Color
    Write-Host ""
}

function Write-SubStep {
    param([string]$Message, [ConsoleColor]$Color = "White")
    Write-Host "   → $Message" -ForegroundColor $Color
}

function Test-ServiceReady {
    param([string]$Url, [int]$MaxAttempts = 30)
    
    for ($i = 1; $i -le $MaxAttempts; $i++) {
        try {
            Invoke-RestMethod -Uri $Url -Method Get -ErrorAction Stop | Out-Null
            return $true
        } catch {
            Start-Sleep -Seconds 2
        }
    }
    return $false
}

# ============================================================================
Write-Step "🚀 CDC PIPELINE - FULL SETUP" "Magenta"
# ============================================================================

Write-Host "This script will:" -ForegroundColor White
Write-Host "   1. Start Docker infrastructure (Postgres, Kafka, etc.)" -ForegroundColor Gray
Write-Host "   2. Register Debezium CDC connector" -ForegroundColor Gray
Write-Host "   3. Run mock transactions to generate CDC events" -ForegroundColor Gray
Write-Host "   4. Verify data is flowing through the pipeline" -ForegroundColor Gray
Write-Host ""

# ============================================================================
Write-Step "📦 PHASE 1: Starting Infrastructure" "Yellow"
# ============================================================================

# Check Docker
Write-SubStep "Checking Docker..." "Gray"
$dockerRunning = docker info 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Docker is not running! Please start Docker Desktop." -ForegroundColor Red
    exit 1
}
Write-SubStep "Docker is running ✅" "Green"

# Start containers
if ($SkipBuild) {
    Write-SubStep "Starting containers (skip build)..." "Gray"
    docker-compose up -d
} else {
    Write-SubStep "Building and starting containers..." "Gray"
    docker-compose up -d --build
}

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Failed to start containers!" -ForegroundColor Red
    exit 1
}

# Wait for Kafka Connect
Write-SubStep "Waiting for Kafka Connect to be ready..." "Gray"
$ready = Test-ServiceReady -Url "http://localhost:8083/connectors" -MaxAttempts 60
if (-not $ready) {
    Write-Host "❌ Kafka Connect did not start in time!" -ForegroundColor Red
    Write-Host "   Check logs: docker-compose logs kafka-connect" -ForegroundColor Yellow
    exit 1
}
Write-SubStep "Kafka Connect is ready ✅" "Green"

# Wait for Schema Registry
Write-SubStep "Waiting for Schema Registry..." "Gray"
$ready = Test-ServiceReady -Url "http://localhost:8081/subjects" -MaxAttempts 30
if ($ready) {
    Write-SubStep "Schema Registry is ready ✅" "Green"
}

# Check PostgreSQL
Write-SubStep "Checking PostgreSQL..." "Gray"
$pgReady = docker exec postgres-cdc pg_isready -U postgres 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-SubStep "PostgreSQL is ready ✅" "Green"
}

Write-Host ""
Write-Host "📊 Running Services:" -ForegroundColor Cyan
docker-compose ps --format "table {{.Name}}\t{{.Status}}\t{{.Ports}}"

# ============================================================================
Write-Step "🔌 PHASE 3: Registering Debezium Connector" "Yellow"
# ============================================================================

# Check if connector already exists
$connectors = Invoke-RestMethod -Uri "http://localhost:8083/connectors" -Method Get -ErrorAction SilentlyContinue
if ($connectors -contains "ecom-postgres-connector") {
    Write-SubStep "Connector already exists, deleting..." "Gray"
    Invoke-RestMethod -Uri "http://localhost:8083/connectors/ecom-postgres-connector" -Method Delete | Out-Null
    Start-Sleep -Seconds 2
}

# Register connector
Write-SubStep "Registering Debezium PostgreSQL connector..." "Gray"
$configPath = Join-Path $PSScriptRoot "..\connectors\debezium-postgres-connector.json"
$configContent = Get-Content -Path $configPath -Raw

try {
    $result = Invoke-RestMethod -Uri "http://localhost:8083/connectors" `
        -Method Post `
        -ContentType "application/json" `
        -Body $configContent
    
    Write-SubStep "Connector registered: $($result.name) ✅" "Green"
} catch {
    Write-Host "❌ Failed to register connector!" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

# Wait for connector to start
Start-Sleep -Seconds 5

# Check connector status
$status = Invoke-RestMethod -Uri "http://localhost:8083/connectors/ecom-postgres-connector/status" -Method Get
Write-SubStep "Connector State: $($status.connector.state)" $(if ($status.connector.state -eq "RUNNING") { "Green" } else { "Yellow" })

if ($status.tasks.Count -gt 0) {
    Write-SubStep "Task State: $($status.tasks[0].state)" $(if ($status.tasks[0].state -eq "RUNNING") { "Green" } else { "Yellow" })
}

# ============================================================================
Write-Step "📊 PHASE 2: Running Mock Transactions" "Yellow"
# ============================================================================

# Install Python dependencies
Write-SubStep "Installing Python dependencies..." "Gray"
pip install -r requirements.txt --quiet 2>$null

Write-SubStep "Starting transaction generator for $TransactionDuration seconds..." "Gray"
Write-Host ""
Write-Host "   💡 Generating INSERT, UPDATE, DELETE operations..." -ForegroundColor Gray
Write-Host "   💡 Watch the logs below to see CDC in action!" -ForegroundColor Gray
Write-Host ""

# Run mock transactions with timeout
$job = Start-Job -ScriptBlock {
    param($path)
    Set-Location $path
    python mock_transactions.py
} -ArgumentList (Get-Location).Path

# Wait for specified duration
Start-Sleep -Seconds $TransactionDuration

# Stop the job
Stop-Job -Job $job -ErrorAction SilentlyContinue
$output = Receive-Job -Job $job
Remove-Job -Job $job -Force -ErrorAction SilentlyContinue

# Show some output
Write-Host $output -ForegroundColor Gray

# ============================================================================
Write-Step "✅ VERIFICATION: Checking Pipeline Status" "Green"
# ============================================================================

# Check orders in PostgreSQL
Write-SubStep "Orders in PostgreSQL:" "Cyan"
$pgOutput = docker exec postgres-cdc psql -U postgres -d source_db -c "SELECT COUNT(*) as total_orders FROM ecom_orders;" 2>$null
Write-Host $pgOutput -ForegroundColor White

# Check Schema Registry subjects
Write-SubStep "Schemas in Schema Registry:" "Cyan"
try {
    $subjects = Invoke-RestMethod -Uri "http://localhost:8081/subjects" -Method Get
    if ($subjects.Count -gt 0) {
        $subjects | ForEach-Object { Write-Host "      📋 $_" -ForegroundColor Gray }
    } else {
        Write-Host "      (No schemas yet - run more transactions)" -ForegroundColor Yellow
    }
} catch {
    Write-Host "      ⚠️ Could not fetch subjects" -ForegroundColor Yellow
}

# Check connector status
Write-SubStep "Connector Status:" "Cyan"
try {
    $status = Invoke-RestMethod -Uri "http://localhost:8083/connectors/ecom-postgres-connector/status" -Method Get
    Write-Host "      Connector: $($status.connector.state)" -ForegroundColor $(if ($status.connector.state -eq "RUNNING") { "Green" } else { "Yellow" })
    if ($status.tasks.Count -gt 0) {
        Write-Host "      Task 0: $($status.tasks[0].state)" -ForegroundColor $(if ($status.tasks[0].state -eq "RUNNING") { "Green" } else { "Yellow" })
    }
} catch {
    Write-Host "      ⚠️ Could not fetch connector status" -ForegroundColor Yellow
}

# ============================================================================
Write-Step "🎉 PIPELINE SETUP COMPLETE!" "Magenta"
# ============================================================================

Write-Host @"
Your CDC Pipeline is now running! Here's what's happening:

   ┌─────────────┐     ┌───────────┐     ┌─────────────┐
   │  PostgreSQL │────▶│  Debezium │────▶│    Kafka    │
   │  (orders)   │ CDC │ Connector │     │   Topics    │
   └─────────────┘     └───────────┘     └─────────────┘

📍 Access Points:
   • PostgreSQL:     localhost:5432 (user: postgres, pass: postgres)
   • Kafka Connect:  http://localhost:8083
   • Schema Registry: http://localhost:8081
   • Kafka:          localhost:9092

📝 Useful Commands:
   # Check connector status
   curl http://localhost:8083/connectors/ecom-postgres-connector/status

   # View Kafka topics (schemas)
   curl http://localhost:8081/subjects

   # Query orders in PostgreSQL
   docker exec -it postgres-cdc psql -U postgres -d source_db -c "SELECT * FROM ecom_orders LIMIT 10;"

   # View Kafka Connect logs
   docker-compose logs -f kafka-connect

   # Run more transactions
   python mock_transactions.py

📦 For Phase 4 (BigQuery):
   1. Place your GCP service account key in: secrets/gcp-service-account.json
   2. Run: .\scripts\register_bigquery_sink.ps1 -GcpProjectId "your-project"

"@ -ForegroundColor White

Write-Host "Happy Data Engineering! 🚀" -ForegroundColor Cyan
Write-Host ""
