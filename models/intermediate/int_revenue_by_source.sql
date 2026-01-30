{{
    config(
        materialized='table',
        tags=['intermediate', 'finance', 'cross-domain']
    )
}}

/*
  Intermediate: Revenue Attribution by Source
  =============================================
  Combines:
  - Finance GL transactions
  - CRM Opportunities (for attribution)
  - Marketing campaigns (for source tracking)
  - Operations orders (for fulfillment)

  Shows complex cross-project joins with environment awareness.
*/

WITH revenue_transactions AS (
    SELECT
        jt.journal_entry_id,
        jt.transaction_date,
        jt.account_id,
        jt.account_code,
        jt.account_name,
        jt.accounted_credit - jt.accounted_debit AS revenue_amount,
        jt.source_document_id,
        jt.cost_center,
        jt.project_id
    FROM {{ ref('stg_finance__transactions') }} jt
    WHERE jt.account_type = 'Revenue'
),

-- Link to CRM opportunities via source document
opportunity_details AS (
    SELECT
        o.opportunity_id,
        o.account_id AS customer_id,
        o.opportunity_name,
        o.lead_source,
        o.campaign_id,
        o.close_date
    FROM {{ ref('stg_crm__opportunities') }} o
    WHERE o.is_won = TRUE
),

-- Get campaign details for attribution
campaigns AS (
    SELECT
        campaign_id,
        campaign_name,
        campaign_type,
        campaign_channel,
        start_date,
        end_date
    FROM {{ source('marketing', 'campaigns') }}
),

-- Order fulfillment data
orders AS (
    SELECT
        order_id,
        customer_id,
        order_date,
        sales_channel
    FROM {{ ref('stg_operations__orders') }}
),

attributed_revenue AS (
    SELECT
        rt.transaction_date,
        rt.revenue_amount,
        rt.account_code,
        rt.account_name,
        rt.cost_center,

        -- Customer attribution
        COALESCE(od.customer_id, ord.customer_id) AS customer_id,

        -- Source attribution
        COALESCE(od.lead_source, ord.sales_channel, 'Unknown') AS revenue_source,

        -- Campaign attribution
        c.campaign_id,
        c.campaign_name,
        c.campaign_type,
        c.campaign_channel,

        -- Time dimensions
        EXTRACT(YEAR FROM rt.transaction_date) AS revenue_year,
        EXTRACT(QUARTER FROM rt.transaction_date) AS revenue_quarter,
        EXTRACT(MONTH FROM rt.transaction_date) AS revenue_month,
        FORMAT_DATE('%Y-%m', rt.transaction_date) AS revenue_period

    FROM revenue_transactions rt
    LEFT JOIN opportunity_details od
        ON rt.source_document_id = od.opportunity_id
    LEFT JOIN orders ord
        ON rt.source_document_id = ord.order_id
    LEFT JOIN campaigns c
        ON od.campaign_id = c.campaign_id
),

final AS (
    SELECT
        revenue_period,
        revenue_year,
        revenue_quarter,
        revenue_month,
        revenue_source,
        campaign_channel,
        cost_center,

        COUNT(DISTINCT customer_id) AS unique_customers,
        COUNT(*) AS transaction_count,
        SUM(revenue_amount) AS total_revenue,

        -- Attribution percentages
        SUM(revenue_amount) / SUM(SUM(revenue_amount)) OVER (
            PARTITION BY revenue_period
        ) AS period_revenue_pct,

        -- Environment
        '{{ var("env") }}' AS _dbt_environment

    FROM attributed_revenue
    GROUP BY 1, 2, 3, 4, 5, 6, 7
)

SELECT * FROM final
