{{
  config(
    materialized='incremental',
    unique_key='order_id',
    partition_by={
      "field": "created_at",
      "data_type": "timestamp",
      "granularity": "day"
    },
    cluster_by=['status', 'is_deleted'],
    description='Fact table: Deduplicated order records with current state and deletion tracking'
  )
}}

/*
============================================================================
FACT_ORDERS - Core Fact Table for E-Commerce Orders
============================================================================
Purpose:
  Provide a clean, deduplicated view of order data with:
  1. Latest state for each order (using ROW_NUMBER for deduplication)
  2. Deletion tracking via is_deleted flag
  3. Change metadata for audit purposes

Deduplication Logic:
  Uses ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY source_ts_ms DESC)
  - PARTITION BY order_id: Groups all CDC events for the same order
  - ORDER BY source_ts_ms DESC: Latest event (highest timestamp) gets row_number = 1
  - WHERE row_num = 1: Keeps only the most recent state

Why This Works:
  - Every change to an order generates a new CDC event with a newer timestamp
  - By taking the latest event, we always have the current state
  - Deletes are captured because we track the 'op' field and set is_deleted = TRUE
  - This handles out-of-order message delivery (common in distributed systems)

Incremental Strategy:
  - On first run: Processes all historical data
  - On subsequent runs: Processes only new CDC events since last run
  - Uses merge strategy to update existing orders with newer state
============================================================================
*/

WITH staged_orders AS (
    SELECT
        order_id,
        customer_name,
        amount,
        status,
        created_at,
        updated_at,
        previous_status,
        previous_amount,
        is_deleted,
        is_created,
        is_updated,
        is_snapshot,
        cdc_operation,
        cdc_timestamp,
        source_ts_ms
    FROM {{ ref('stg_orders') }}
    
    {% if is_incremental() %}
    -- Only process new CDC events since last run
    WHERE cdc_timestamp > (SELECT MAX(cdc_timestamp) FROM {{ this }})
    {% endif %}
),

-- Deduplicate to get latest state per order
deduplicated AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY order_id 
            ORDER BY source_ts_ms DESC
        ) AS row_num
    FROM staged_orders
),

-- Keep only the latest state for each order
latest_state AS (
    SELECT
        -- Primary Key
        order_id,
        
        -- Order Details
        customer_name,
        CAST(amount AS FLOAT64) AS amount,
        status,
        
        -- Timestamps
        created_at,
        updated_at,
        cdc_timestamp AS last_cdc_timestamp,
        
        -- Status Tracking
        is_deleted,
        CASE 
            WHEN is_deleted THEN 'DELETED'
            WHEN status = 'SHIPPED' THEN 'FULFILLED'
            WHEN status = 'CANCELLED' THEN 'CANCELLED'
            WHEN status = 'PENDING' THEN 'ACTIVE'
            ELSE 'UNKNOWN'
        END AS order_lifecycle_status,
        
        -- Change Tracking
        previous_status,
        CASE 
            WHEN previous_status IS NOT NULL AND previous_status != status 
            THEN TRUE 
            ELSE FALSE 
        END AS had_status_change,
        
        -- CDC Metadata (for debugging/audit)
        cdc_operation AS last_cdc_operation,
        
        -- Processing Metadata
        CURRENT_TIMESTAMP() AS dbt_updated_at
        
    FROM deduplicated
    WHERE row_num = 1
)

SELECT * FROM latest_state
