# ============================================================================
# Register BigQuery Sink Connector (PowerShell)
# ============================================================================
# Prerequisites:
# 1. Place your GCP service account JSON key at:
#    ./secrets/gcp-service-account.json
# 2. Update GCP_PROJECT_ID in the connector config or use environment variable
# ============================================================================

param(
    [string]$GcpProjectId = $env:GCP_PROJECT_ID
)

$CONNECT_URL = "http://localhost:8083"
$CONNECTOR_CONFIG = "..\connectors\bigquery-sink-connector.json"

Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "🔌 Registering BigQuery Sink Connector" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan

# Check for GCP Project ID
if ([string]::IsNullOrEmpty($GcpProjectId)) {
    Write-Host "❌ Error: GCP_PROJECT_ID is required!" -ForegroundColor Red
    Write-Host "   Usage: .\register_bigquery_sink.ps1 -GcpProjectId 'your-project-id'" -ForegroundColor Yellow
    Write-Host "   Or set environment variable: `$env:GCP_PROJECT_ID = 'your-project-id'" -ForegroundColor Yellow
    exit 1
}

Write-Host "   GCP Project: $GcpProjectId" -ForegroundColor Gray

# Check if Kafka Connect is ready
Write-Host "⏳ Checking Kafka Connect availability..." -ForegroundColor Yellow
$ready = $false
$maxAttempts = 30
$attempt = 0

while (-not $ready -and $attempt -lt $maxAttempts) {
    try {
        $response = Invoke-RestMethod -Uri "$CONNECT_URL/connectors" -Method Get -ErrorAction Stop
        $ready = $true
        Write-Host "✅ Kafka Connect is ready!" -ForegroundColor Green
    }
    catch {
        $attempt++
        Write-Host "   Attempt $attempt/$maxAttempts - Waiting for Kafka Connect..." -ForegroundColor Gray
        Start-Sleep -Seconds 5
    }
}

if (-not $ready) {
    Write-Host "❌ Kafka Connect is not available after $maxAttempts attempts." -ForegroundColor Red
    exit 1
}

# Check if connector already exists
try {
    $connectors = Invoke-RestMethod -Uri "$CONNECT_URL/connectors" -Method Get
    if ($connectors -contains "bigquery-sink-connector") {
        Write-Host "⚠️  Connector 'bigquery-sink-connector' already exists." -ForegroundColor Yellow
        Write-Host "   Deleting existing connector..." -ForegroundColor Yellow
        Invoke-RestMethod -Uri "$CONNECT_URL/connectors/bigquery-sink-connector" -Method Delete
        Start-Sleep -Seconds 2
        Write-Host "✅ Deleted existing connector." -ForegroundColor Green
    }
}
catch {
    # Connector doesn't exist, continue
}

# Read and update the connector config with GCP Project ID
Write-Host "📤 Registering connector..." -ForegroundColor Cyan
$configPath = Join-Path $PSScriptRoot $CONNECTOR_CONFIG
$configContent = Get-Content -Path $configPath -Raw
$configContent = $configContent -replace '\$\{GCP_PROJECT_ID\}', $GcpProjectId

try {
    $result = Invoke-RestMethod -Uri "$CONNECT_URL/connectors" `
        -Method Post `
        -ContentType "application/json" `
        -Body $configContent
    
    Write-Host "✅ Connector registered successfully!" -ForegroundColor Green
    $result | ConvertTo-Json -Depth 10
}
catch {
    Write-Host "❌ Failed to register connector:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

# Wait for connector to start
Write-Host ""
Write-Host "⏳ Waiting for connector to start..." -ForegroundColor Yellow
Start-Sleep -Seconds 5

# Check status
Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "📊 Connector Status" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan

try {
    $status = Invoke-RestMethod -Uri "$CONNECT_URL/connectors/bigquery-sink-connector/status" -Method Get
    $status | ConvertTo-Json -Depth 10
    
    if ($status.connector.state -eq "RUNNING") {
        Write-Host ""
        Write-Host "✅ BigQuery Sink Connector is RUNNING!" -ForegroundColor Green
    }
    else {
        Write-Host ""
        Write-Host "⚠️  Connector state: $($status.connector.state)" -ForegroundColor Yellow
    }
}
catch {
    Write-Host "❌ Failed to get connector status:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
}

Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "✅ Done! BigQuery Sink registration complete." -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
