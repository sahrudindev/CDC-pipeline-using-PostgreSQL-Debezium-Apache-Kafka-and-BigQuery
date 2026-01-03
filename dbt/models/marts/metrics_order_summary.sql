{{
  config(
    materialized='table',
    description='Metrics table: Aggregated order statistics by status and time period'
  )
}}

/*
============================================================================
METRICS_ORDER_SUMMARY - Order Analytics Summary
============================================================================
Purpose:
  Provide aggregated metrics for reporting and dashboards
============================================================================
*/

WITH order_facts AS (
    SELECT * FROM {{ ref('fact_orders') }}
    WHERE NOT is_deleted  -- Exclude deleted orders from active metrics
),

-- Daily aggregations
daily_stats AS (
    SELECT
        DATE(created_at) AS order_date,
        status,
        COUNT(*) AS order_count,
        SUM(amount) AS total_amount,
        AVG(amount) AS avg_amount,
        MIN(amount) AS min_amount,
        MAX(amount) AS max_amount
    FROM order_facts
    GROUP BY 1, 2
),

-- Overall summary
overall_summary AS (
    SELECT
        'ALL_TIME' AS period,
        COUNT(*) AS total_orders,
        COUNT(CASE WHEN status = 'PENDING' THEN 1 END) AS pending_orders,
        COUNT(CASE WHEN status = 'SHIPPED' THEN 1 END) AS shipped_orders,
        COUNT(CASE WHEN status = 'CANCELLED' THEN 1 END) AS cancelled_orders,
        SUM(amount) AS total_revenue,
        SUM(CASE WHEN status = 'SHIPPED' THEN amount ELSE 0 END) AS fulfilled_revenue,
        AVG(amount) AS avg_order_value
    FROM order_facts
)

SELECT
    d.order_date,
    d.status,
    d.order_count,
    d.total_amount,
    d.avg_amount,
    d.min_amount,
    d.max_amount,
    -- Running totals
    SUM(d.order_count) OVER (
        PARTITION BY d.status 
        ORDER BY d.order_date
    ) AS cumulative_order_count,
    SUM(d.total_amount) OVER (
        PARTITION BY d.status 
        ORDER BY d.order_date
    ) AS cumulative_amount,
    -- Processing timestamp
    CURRENT_TIMESTAMP() AS dbt_updated_at
FROM daily_stats d
ORDER BY d.order_date DESC, d.status
