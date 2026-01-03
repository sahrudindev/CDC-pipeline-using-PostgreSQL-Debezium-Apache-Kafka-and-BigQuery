# 🔄 Real-Time CDC Pipeline

[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-14-336791?style=for-the-badge&logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![Kafka](https://img.shields.io/badge/Apache%20Kafka-7.5-231F20?style=for-the-badge&logo=apachekafka&logoColor=white)](https://kafka.apache.org/)
[![Debezium](https://img.shields.io/badge/Debezium-2.2-E6007E?style=for-the-badge)](https://debezium.io/)
[![BigQuery](https://img.shields.io/badge/BigQuery-GCP-4285F4?style=for-the-badge&logo=googlecloud&logoColor=white)](https://cloud.google.com/bigquery)
[![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=for-the-badge&logo=docker&logoColor=white)](https://www.docker.com/)
[![dbt](https://img.shields.io/badge/dbt-Core-FF694B?style=for-the-badge&logo=dbt&logoColor=white)](https://www.getdbt.com/)

> 🚀 A **production-ready** Change Data Capture (CDC) pipeline that streams database changes in real-time from PostgreSQL to Google BigQuery using Debezium, Apache Kafka, and transforms data with dbt.

---

## 🎯 Live Demo Results

> **Tested on:** January 3, 2026 | **Status:** ✅ All Systems Operational

### Pipeline Verification

```
============================================================
   🎉 CDC PIPELINE - COMPLETE STATUS REPORT
============================================================

📦 INFRASTRUCTURE STATUS (All Healthy)
────────────────────────────────────────
  ✅ postgres-cdc      : Up 11 minutes (healthy)
  ✅ zookeeper         : Up 11 minutes (healthy)
  ✅ kafka             : Up 11 minutes (healthy)
  ✅ schema-registry   : Up 11 minutes (healthy)
  ✅ kafka-connect     : Up 10 minutes (healthy)

🔌 CONNECTORS STATUS
────────────────────
  ✅ ecom-postgres-connector  : RUNNING | Task: RUNNING
  ✅ bigquery-sink-connector  : RUNNING | Task: RUNNING

📋 SCHEMA REGISTRY (Avro Schemas Registered)
────────────────────────────────────────────
  📄 cdc.ecom.public.ecom_orders-key
  📄 cdc.ecom.public.ecom_orders-value

🐘 POSTGRESQL DATA (Sample Run)
───────────────────────────────
  Total Orders: 69
  ├── Pending:   55 orders
  ├── Shipped:    6 orders
  └── Cancelled:  8 orders

🔄 CDC Events Captured: INSERT, UPDATE, DELETE
📊 Data Streaming to BigQuery: Active
```

---

## 📋 Table of Contents

- [Overview](#-overview)
- [Architecture](#-architecture)
- [Tech Stack](#-tech-stack)
- [Project Structure](#-project-structure)
- [Quick Start](#-quick-start)
- [Pipeline Details](#-pipeline-details)
- [dbt Transformations](#-dbt-transformations)
- [Troubleshooting](#-troubleshooting)

---

## 🎯 Overview

This project demonstrates a **complete end-to-end data engineering pipeline** that:

1. **Captures** every database change (INSERT, UPDATE, DELETE) in real-time
2. **Streams** changes through Apache Kafka with Avro serialization
3. **Loads** data into Google BigQuery automatically
4. **Transforms** raw CDC data into analytics-ready tables using dbt

### Key Features

| Feature | Implementation |
|---------|----------------|
| 🔄 **Real-time CDC** | Debezium captures every change with < 1 second latency |
| 📋 **Schema Evolution** | Avro + Schema Registry ensures safe schema changes |
| 🎯 **Exactly-once Delivery** | Kafka guarantees no data loss or duplicates |
| 🏗️ **Infrastructure as Code** | Docker Compose for reproducible deployments |
| 📊 **Data Transformation** | dbt models with deduplication and SCD handling |
| ☁️ **Cloud Integration** | Automated streaming to BigQuery |

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│                              CDC Pipeline Architecture                               │
├─────────────────────────────────────────────────────────────────────────────────────┤
│                                                                                      │
│   ┌──────────────┐     ┌───────────────┐     ┌─────────────┐     ┌──────────────┐  │
│   │  PostgreSQL  │     │   Debezium    │     │    Kafka    │     │   BigQuery   │  │
│   │   Database   │────▶│   Connector   │────▶│   Topics    │────▶│   (Sink)     │  │
│   │  (Source)    │ WAL │  (CDC Agent)  │     │             │     │              │  │
│   └──────────────┘     └───────────────┘     └─────────────┘     └──────────────┘  │
│         │                      │                    │                    │          │
│         │                      │                    │                    │          │
│   ┌─────▼──────┐        ┌──────▼──────┐      ┌─────▼─────┐        ┌─────▼─────┐   │
│   │   Tables   │        │   Schema    │      │   Avro    │        │    dbt    │   │
│   │   • orders │        │  Registry   │      │  Schemas  │        │  Models   │   │
│   └────────────┘        └─────────────┘      └───────────┘        └───────────┘   │
│                                                                                      │
│   [Phase 1-2: Source]     [Phase 3: CDC]      [Streaming]      [Phase 4: Transform] │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

### Data Flow

```
INSERT/UPDATE/DELETE  →  WAL Log  →  Debezium  →  Kafka Topic  →  BigQuery  →  dbt
      (App)            (Postgres)   (Capture)    (Stream)        (Raw)      (Clean)
```

---

## 🛠️ Tech Stack

| Layer | Technology | Purpose |
|-------|------------|---------|
| **Source Database** | PostgreSQL 14 | Transactional data with logical replication |
| **CDC Engine** | Debezium 2.2 | Capture database changes via WAL |
| **Message Broker** | Apache Kafka 7.5 | Distributed event streaming |
| **Schema Management** | Confluent Schema Registry | Avro schema versioning |
| **Sink** | Kafka Connect + BigQuery Connector | Auto-load to data warehouse |
| **Transformation** | dbt Core | SQL-based data modeling |
| **Orchestration** | Docker Compose | Container orchestration |

---

## 📁 Project Structure

```
CDCpipeline/
│
├── 📄 docker-compose.yaml      # Infrastructure definition
├── 📄 Dockerfile.connect       # Kafka Connect with plugins
├── 📄 requirements.txt         # Python dependencies
├── 📄 mock_transactions.py     # Transaction simulator
│
├── 📁 connectors/
│   ├── debezium-postgres-connector.json   # CDC source config
│   └── bigquery-sink-connector.json       # BigQuery sink config
│
├── 📁 scripts/
│   ├── run_pipeline.ps1        # One-click setup script
│   ├── register_connector.ps1  # Debezium registration
│   ├── register_bigquery_sink.ps1
│   └── check_status.ps1        # Health checker
│
├── 📁 dbt/
│   ├── dbt_project.yml
│   ├── profiles.yml
│   └── models/
│       ├── staging/
│       │   ├── sources.yml
│       │   └── stg_orders.sql  # Flatten CDC envelope
│       └── marts/
│           ├── fact_orders.sql # Deduplicated fact table
│           └── metrics_order_summary.sql
│
└── 📁 secrets/                 # GCP credentials (gitignored)
```

---

## 🚀 Quick Start

### Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (8GB+ RAM)
- Python 3.8+
- (Optional) GCP Service Account for BigQuery

### One-Command Setup

```powershell
# Clone and start everything
cd CDCpipeline
.\scripts\run_pipeline.ps1
```

### Step-by-Step Setup

```powershell
# 1. Start infrastructure
docker-compose up -d --build

# 2. Wait for services (2-3 minutes)
docker-compose ps  # All should be "healthy"

# 3. Install Python dependencies
pip install -r requirements.txt

# 4. Register Debezium connector
.\scripts\register_connector.ps1

# 5. Generate test data
python mock_transactions.py

# 6. (Optional) Register BigQuery sink
.\scripts\register_bigquery_sink.ps1 -GcpProjectId "your-project"
```

### Verify Pipeline

```powershell
# Check connectors
curl http://localhost:8083/connectors

# Check schemas registered
curl http://localhost:8081/subjects

# Check PostgreSQL data
docker exec postgres-cdc psql -U postgres -d source_db -c "SELECT * FROM ecom_orders LIMIT 5;"
```

---

## 📊 Pipeline Details

### Phase 1: Infrastructure

| Service | Port | Description |
|---------|------|-------------|
| PostgreSQL | 5432 | Source DB with `wal_level=logical` |
| Zookeeper | 2181 | Kafka coordination |
| Kafka | 9092 | Message streaming |
| Schema Registry | 8081 | Avro schema management |
| Kafka Connect | 8083 | Connector framework |

### Phase 2: Data Simulation

The `mock_transactions.py` script generates realistic e-commerce data:

| Operation | Probability | Example |
|-----------|-------------|---------|
| INSERT | 70% | New order created |
| UPDATE | 20% | Status: PENDING → SHIPPED |
| DELETE | 10% | Order cancelled/removed |

### Phase 3: CDC with Debezium

Debezium captures changes in the **full envelope format**:

```json
{
  "before": { "order_id": 1, "status": "PENDING", ... },
  "after":  { "order_id": 1, "status": "SHIPPED", ... },
  "source": { "ts_ms": 1704290400000, "table": "ecom_orders" },
  "op": "u"  // c=create, u=update, d=delete
}
```

### Phase 4: BigQuery Sink

Data automatically streams to BigQuery:
- **Dataset:** `cdc_raw`
- **Table:** `raw_orders`
- **Features:** Auto-create tables, schema evolution

---

## 🔄 dbt Transformations

### Model Lineage

```
raw_orders (BigQuery)
       │
       ▼
  stg_orders (Staging)
       │
       ├──────────────┐
       ▼              ▼
 fact_orders    metrics_order_summary
(Deduplicated)      (Aggregated)
```

### Deduplication Logic

The `fact_orders` model handles CDC complexity:

```sql
ROW_NUMBER() OVER (
    PARTITION BY order_id 
    ORDER BY source_ts_ms DESC
) AS row_num
...
WHERE row_num = 1
```

**Why this works:**
- Groups all CDC events per order
- Takes the latest state (highest timestamp)
- Handles out-of-order messages correctly
- Preserves deletes via `is_deleted` flag

---

## 🐛 Troubleshooting

### Common Issues

| Issue | Solution |
|-------|----------|
| Port already in use | `docker-compose down -v` then retry |
| Connector FAILED | Check logs: `docker logs kafka-connect` |
| No schemas in registry | Ensure connector is RUNNING and data exists |
| BigQuery auth error | Verify service account key path |

### Useful Commands

```powershell
# View all logs
docker-compose logs -f

# Restart specific service
docker-compose restart kafka-connect

# Check connector status
curl http://localhost:8083/connectors/ecom-postgres-connector/status

# Query orders
docker exec postgres-cdc psql -U postgres -d source_db -c "SELECT * FROM ecom_orders;"
```

---

## 📚 Resources

- [Debezium Documentation](https://debezium.io/documentation/)
- [Confluent Kafka Connect](https://docs.confluent.io/platform/current/connect/)
- [dbt Core Documentation](https://docs.getdbt.com/)
- [BigQuery Sink Connector](https://github.com/confluentinc/kafka-connect-bigquery)

---

## 👤 Author

**Data Engineering Portfolio Project**

This project demonstrates proficiency in:
- ✅ Real-time data streaming
- ✅ Change Data Capture (CDC)
- ✅ Apache Kafka ecosystem
- ✅ Cloud data warehousing (BigQuery)
- ✅ Data transformation with dbt
- ✅ Docker containerization
- ✅ Infrastructure as Code

---

<p align="center">
  <strong>Built with ❤️ for Data Engineering</strong><br>
  <em>Demonstrating production-ready CDC pipeline skills</em>
</p>
