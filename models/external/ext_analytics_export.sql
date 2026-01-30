{{
    config(
        materialized='table',
        dataset_type='external',
        partition_by={
            'field': 'report_date',
            'data_type': 'date',
            'granularity': 'month'
        },
        tags=['external', 'export', 'analytics']
    )
}}

/*
  EXTERNAL: Analytics Export for BI Tools
  =========================================
  Flattened, denormalized export for external BI tools.
  Optimized for Looker, Tableau, Power BI consumption.

  Dataset Routing: EXTERNAL dataset (e.g., uat1_external)

  Consumers: External BI Tools, Partner Dashboards
*/

WITH dashboard_data AS (
    SELECT * FROM {{ ref('mart_executive_dashboard') }}
    WHERE report_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 2 YEAR)
),

export AS (
    SELECT
        -- Date Dimensions
        report_date,
        EXTRACT(YEAR FROM report_date) AS year,
        EXTRACT(QUARTER FROM report_date) AS quarter,
        EXTRACT(MONTH FROM report_date) AS month,
        FORMAT_DATE('%Y-%m', report_date) AS year_month,

        -- Revenue Metrics
        gross_revenue,
        net_revenue,
        rolling_30d_revenue,

        -- Sales Metrics
        new_opportunities,
        new_pipeline_value,
        won_value,
        lost_value,
        ROUND(win_rate * 100, 2) AS win_rate_pct,

        -- Operations Metrics
        orders_placed,
        ordering_customers,
        order_value,
        avg_order_value,

        -- Marketing Metrics
        emails_sent,
        emails_opened,
        ROUND(email_open_rate * 100, 2) AS email_open_rate_pct,

        -- Export Metadata
        '{{ var("env") }}' AS source_environment,
        '{{ get_external_dataset() }}' AS source_dataset,
        CURRENT_TIMESTAMP() AS exported_at

    FROM dashboard_data
)

SELECT * FROM export
