# ============================================================================
# CDC Pipeline Status Checker (PowerShell)
# ============================================================================
# Quick status check for all CDC pipeline components
# ============================================================================

$CONNECT_URL = "http://localhost:8083"
$SCHEMA_REGISTRY_URL = "http://localhost:8081"

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "📊 CDC Pipeline Status Check" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""

# Check Kafka Connect
Write-Host "🔌 Kafka Connect:" -ForegroundColor Yellow
try {
    $plugins = Invoke-RestMethod -Uri "$CONNECT_URL/connector-plugins" -Method Get -ErrorAction Stop
    $debeziumPlugin = $plugins | Where-Object { $_.class -like "*PostgresConnector*" }
    if ($debeziumPlugin) {
        Write-Host "   ✅ Running - Debezium plugin installed" -ForegroundColor Green
    } else {
        Write-Host "   ⚠️  Running - But Debezium plugin NOT found!" -ForegroundColor Yellow
    }
}
catch {
    Write-Host "   ❌ Not available" -ForegroundColor Red
}

# Check Schema Registry
Write-Host ""
Write-Host "📋 Schema Registry:" -ForegroundColor Yellow
try {
    $subjects = Invoke-RestMethod -Uri "$SCHEMA_REGISTRY_URL/subjects" -Method Get -ErrorAction Stop
    Write-Host "   ✅ Running - $($subjects.Count) subjects registered" -ForegroundColor Green
    if ($subjects.Count -gt 0) {
        Write-Host "   📝 Subjects:" -ForegroundColor Gray
        $subjects | ForEach-Object { Write-Host "      - $_" -ForegroundColor Gray }
    }
}
catch {
    Write-Host "   ❌ Not available" -ForegroundColor Red
}

# Check Connectors
Write-Host ""
Write-Host "🔗 Connectors:" -ForegroundColor Yellow
try {
    $connectors = Invoke-RestMethod -Uri "$CONNECT_URL/connectors" -Method Get -ErrorAction Stop
    if ($connectors.Count -eq 0) {
        Write-Host "   ⚠️  No connectors registered" -ForegroundColor Yellow
    } else {
        foreach ($connector in $connectors) {
            try {
                $status = Invoke-RestMethod -Uri "$CONNECT_URL/connectors/$connector/status" -Method Get
                $state = $status.connector.state
                $taskStates = ($status.tasks | ForEach-Object { $_.state }) -join ", "
                
                if ($state -eq "RUNNING") {
                    Write-Host "   ✅ $connector - $state (Tasks: $taskStates)" -ForegroundColor Green
                } else {
                    Write-Host "   ⚠️  $connector - $state (Tasks: $taskStates)" -ForegroundColor Yellow
                }
            }
            catch {
                Write-Host "   ❌ $connector - Error getting status" -ForegroundColor Red
            }
        }
    }
}
catch {
    Write-Host "   ❌ Cannot retrieve connectors" -ForegroundColor Red
}

# Check Kafka Topics (via Kafka Connect internal topics)
Write-Host ""
Write-Host "📨 Kafka Topics (CDC):" -ForegroundColor Yellow
try {
    $subjects = Invoke-RestMethod -Uri "$SCHEMA_REGISTRY_URL/subjects" -Method Get -ErrorAction Stop
    $cdcTopics = $subjects | Where-Object { $_ -like "cdc.*" }
    if ($cdcTopics.Count -gt 0) {
        Write-Host "   ✅ CDC topics detected:" -ForegroundColor Green
        $cdcTopics | ForEach-Object { 
            $topicName = $_ -replace "-value$", "" -replace "-key$", ""
            Write-Host "      - $topicName" -ForegroundColor Gray
        }
    } else {
        Write-Host "   ⚠️  No CDC topics yet (run mock_transactions.py to generate data)" -ForegroundColor Yellow
    }
}
catch {
    Write-Host "   ❌ Cannot check topics" -ForegroundColor Red
}

# PostgreSQL connection test
Write-Host ""
Write-Host "🐘 PostgreSQL:" -ForegroundColor Yellow
$pgResult = docker exec postgres-cdc psql -U postgres -d source_db -c "SELECT COUNT(*) as order_count FROM ecom_orders;" 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "   ✅ Connected" -ForegroundColor Green
    $count = ($pgResult | Select-String -Pattern "\d+" | Select-Object -First 1).Matches.Value
    if ($count) {
        Write-Host "   📊 Orders in table: $count" -ForegroundColor Gray
    }
} else {
    $pgCheck = docker exec postgres-cdc pg_isready -U postgres 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "   ✅ Running (table may not exist yet)" -ForegroundColor Green
    } else {
        Write-Host "   ❌ Not available" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "============================================" -ForegroundColor Cyan
Write-Host ""
