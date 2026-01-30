{{
    config(
        materialized='table',
        partition_by={
            'field': 'report_date',
            'data_type': 'date',
            'granularity': 'month'
        },
        tags=['mart', 'executive', 'kpi']
    )
}}

/*
  Mart: Executive Dashboard Metrics
  ===================================
  Aggregates KPIs from ALL source systems:
  - Finance: Revenue, margins, cash flow
  - CRM: Pipeline, conversion rates
  - Operations: Order metrics, fulfillment
  - Marketing: Campaign performance

  This model demonstrates the full power of environment-aware
  multi-source configuration.
*/

{% set report_date = "CURRENT_DATE()" %}

WITH date_spine AS (
    SELECT
        date_day AS report_date
    FROM UNNEST(
        GENERATE_DATE_ARRAY(
            DATE_SUB(CURRENT_DATE(), INTERVAL 365 DAY),
            CURRENT_DATE()
        )
    ) AS date_day
),

-- Finance Metrics
daily_revenue AS (
    SELECT
        transaction_date AS report_date,
        SUM(CASE WHEN accounted_credit > 0 THEN accounted_credit ELSE 0 END) AS gross_revenue,
        SUM(CASE WHEN account_type = 'Revenue' THEN accounted_credit - accounted_debit ELSE 0 END) AS net_revenue
    FROM {{ ref('stg_finance__transactions') }}
    GROUP BY 1
),

-- CRM Pipeline Metrics
daily_pipeline AS (
    SELECT
        DATE(created_date) AS report_date,
        COUNT(*) AS new_opportunities,
        SUM(amount) AS new_pipeline_value,
        SUM(CASE WHEN is_won THEN amount ELSE 0 END) AS won_value,
        SUM(CASE WHEN is_closed AND NOT is_won THEN amount ELSE 0 END) AS lost_value
    FROM {{ ref('stg_crm__opportunities') }}
    GROUP BY 1
),

-- Operations Metrics
daily_orders AS (
    SELECT
        order_date AS report_date,
        COUNT(DISTINCT order_id) AS orders_placed,
        COUNT(DISTINCT customer_id) AS ordering_customers,
        SUM(order_total) AS order_value,
        AVG(order_total) AS avg_order_value
    FROM {{ ref('stg_operations__orders') }}
    WHERE order_status != 'cancelled'
    GROUP BY 1
),

-- Marketing Metrics (direct source reference)
daily_marketing AS (
    SELECT
        DATE(sent_at) AS report_date,
        COUNT(*) AS emails_sent,
        SUM(CASE WHEN opened THEN 1 ELSE 0 END) AS emails_opened,
        SUM(CASE WHEN clicked THEN 1 ELSE 0 END) AS emails_clicked
    FROM {{ source('marketing', 'email_sends') }} es
    LEFT JOIN {{ source('marketing', 'email_opens') }} eo
        ON es.send_id = eo.send_id
    LEFT JOIN {{ source('marketing', 'email_clicks') }} ec
        ON es.send_id = ec.send_id
    GROUP BY 1
),

-- Customer metrics
daily_customers AS (
    SELECT
        report_date,
        customer_tier,
        COUNT(*) AS customer_count,
        SUM(lifetime_value) AS tier_ltv,
        AVG(health_score) AS avg_health_score
    FROM {{ ref('int_customer_360') }}
    CROSS JOIN (SELECT CURRENT_DATE() AS report_date)
    GROUP BY 1, 2
),

combined AS (
    SELECT
        ds.report_date,

        -- Revenue Metrics
        COALESCE(dr.gross_revenue, 0) AS gross_revenue,
        COALESCE(dr.net_revenue, 0) AS net_revenue,

        -- Pipeline Metrics
        COALESCE(dp.new_opportunities, 0) AS new_opportunities,
        COALESCE(dp.new_pipeline_value, 0) AS new_pipeline_value,
        COALESCE(dp.won_value, 0) AS won_value,
        COALESCE(dp.lost_value, 0) AS lost_value,
        SAFE_DIVIDE(dp.won_value, dp.won_value + dp.lost_value) AS win_rate,

        -- Order Metrics
        COALESCE(do.orders_placed, 0) AS orders_placed,
        COALESCE(do.ordering_customers, 0) AS ordering_customers,
        COALESCE(do.order_value, 0) AS order_value,
        do.avg_order_value,

        -- Marketing Metrics
        COALESCE(dm.emails_sent, 0) AS emails_sent,
        COALESCE(dm.emails_opened, 0) AS emails_opened,
        SAFE_DIVIDE(dm.emails_opened, dm.emails_sent) AS email_open_rate,
        SAFE_DIVIDE(dm.emails_clicked, dm.emails_opened) AS email_click_rate,

        -- Running Totals (30-day)
        SUM(COALESCE(dr.net_revenue, 0)) OVER (
            ORDER BY ds.report_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) AS rolling_30d_revenue,

        SUM(COALESCE(do.orders_placed, 0)) OVER (
            ORDER BY ds.report_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) AS rolling_30d_orders,

        -- YoY Comparison placeholders
        LAG(COALESCE(dr.net_revenue, 0), 365) OVER (
            ORDER BY ds.report_date
        ) AS revenue_yoy,

        -- Environment
        '{{ var("env") }}' AS _dbt_environment,
        '{{ get_env_project_id() }}' AS _source_project,
        '{{ get_env_gcs_bucket() }}' AS _gcs_bucket

    FROM date_spine ds
    LEFT JOIN daily_revenue dr ON ds.report_date = dr.report_date
    LEFT JOIN daily_pipeline dp ON ds.report_date = dp.report_date
    LEFT JOIN daily_orders do ON ds.report_date = do.report_date
    LEFT JOIN daily_marketing dm ON ds.report_date = dm.report_date
)

SELECT * FROM combined
