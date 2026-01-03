{{
  config(
    materialized='view',
    description='Staging layer: Flattens and cleans raw CDC data from Debezium'
  )
}}

/*
============================================================================
STG_ORDERS - Staging Model for CDC Orders
============================================================================
Purpose:
  Flatten the Debezium envelope structure and extract relevant fields
  from the nested JSON structure.

Input:
  - raw_orders: Raw CDC events with Debezium envelope (before, after, source, op)

Output:
  - Flattened order records with CDC metadata for downstream processing
============================================================================
*/

WITH source_data AS (
    SELECT
        *,
        -- Extract source metadata for deduplication
        COALESCE(source.ts_ms, ts_ms) AS source_ts_ms,
        source.lsn AS source_lsn
    FROM {{ source('cdc_raw', 'raw_orders') }}
),

flattened AS (
    SELECT
        -- CDC Metadata
        op AS cdc_operation,
        TIMESTAMP_MILLIS(source_ts_ms) AS cdc_timestamp,
        source_lsn,
        kafka_timestamp,
        
        -- Record Key (always available)
        COALESCE(
            after.order_id,
            before.order_id
        ) AS order_id,
        
        -- Current State (from 'after' for INSERT/UPDATE, from 'before' for DELETE)
        CASE 
            WHEN op = 'd' THEN before.customer_name
            ELSE after.customer_name
        END AS customer_name,
        
        CASE 
            WHEN op = 'd' THEN before.amount
            ELSE after.amount
        END AS amount,
        
        CASE 
            WHEN op = 'd' THEN before.status
            ELSE after.status
        END AS status,
        
        CASE 
            WHEN op = 'd' THEN TIMESTAMP(before.created_at)
            ELSE TIMESTAMP(after.created_at)
        END AS created_at,
        
        CASE 
            WHEN op = 'd' THEN TIMESTAMP(before.updated_at)
            ELSE TIMESTAMP(after.updated_at)
        END AS updated_at,
        
        -- Previous State (for audit trail)
        before.status AS previous_status,
        before.amount AS previous_amount,
        
        -- Flags
        CASE WHEN op = 'd' THEN TRUE ELSE FALSE END AS is_deleted,
        CASE WHEN op = 'c' THEN TRUE ELSE FALSE END AS is_created,
        CASE WHEN op = 'u' THEN TRUE ELSE FALSE END AS is_updated,
        CASE WHEN op = 'r' THEN TRUE ELSE FALSE END AS is_snapshot,
        
        -- Raw source timestamp for ordering
        source_ts_ms
        
    FROM source_data
    WHERE order_id IS NOT NULL  -- Safety filter
)

SELECT * FROM flattened
