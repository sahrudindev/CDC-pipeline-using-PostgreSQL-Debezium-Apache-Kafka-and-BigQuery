#!/bin/bash
# ============================================================================
# Register Debezium PostgreSQL Connector
# ============================================================================
# This script registers the Debezium connector with Kafka Connect
# ============================================================================

CONNECT_URL="http://localhost:8083"
CONNECTOR_CONFIG="../connectors/debezium-postgres-connector.json"

echo "=============================================="
echo "🔌 Registering Debezium PostgreSQL Connector"
echo "=============================================="

# Check if Kafka Connect is ready
echo "⏳ Checking Kafka Connect availability..."
until curl -s -f "$CONNECT_URL/connectors" > /dev/null 2>&1; do
    echo "   Waiting for Kafka Connect to be ready..."
    sleep 5
done
echo "✅ Kafka Connect is ready!"

# Check if connector already exists
EXISTING=$(curl -s "$CONNECT_URL/connectors" | grep -o '"ecom-postgres-connector"')

if [ -n "$EXISTING" ]; then
    echo "⚠️  Connector 'ecom-postgres-connector' already exists."
    echo "   Deleting existing connector..."
    curl -s -X DELETE "$CONNECT_URL/connectors/ecom-postgres-connector"
    sleep 2
    echo "✅ Deleted existing connector."
fi

# Register the connector
echo "📤 Registering connector..."
RESPONSE=$(curl -s -X POST \
    -H "Content-Type: application/json" \
    -d @"$CONNECTOR_CONFIG" \
    "$CONNECT_URL/connectors")

echo "$RESPONSE" | python -m json.tool 2>/dev/null || echo "$RESPONSE"

# Wait for connector to start
echo ""
echo "⏳ Waiting for connector to start..."
sleep 5

# Check status
echo ""
echo "=============================================="
echo "📊 Connector Status"
echo "=============================================="
curl -s "$CONNECT_URL/connectors/ecom-postgres-connector/status" | python -m json.tool

echo ""
echo "=============================================="
echo "✅ Done! Connector registration complete."
echo "=============================================="
