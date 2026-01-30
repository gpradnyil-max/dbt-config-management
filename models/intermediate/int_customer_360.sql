{{
    config(
        materialized='table',
        tags=['intermediate', 'customer', 'cross-domain']
    )
}}

/*
  Intermediate: Customer 360 View
  =================================
  Demonstrates combining data from MULTIPLE source projects:
  - CRM (Salesforce)
  - Operations (Order system)
  - Finance (AR/Billing)
  - Marketing (Campaign engagement)

  Each source resolves to environment-specific project/dataset.
*/

WITH crm_accounts AS (
    SELECT * FROM {{ ref('stg_crm__accounts') }}
),

-- Direct source reference for data not in staging models
ar_customers AS (
    SELECT
        customer_id,
        credit_limit,
        payment_terms,
        current_balance,
        last_payment_date
    FROM {{ source('finance', 'ar_customers') }}
),

-- Order aggregates
order_summary AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(order_total) AS lifetime_value,
        MIN(order_date) AS first_order_date,
        MAX(order_date) AS last_order_date,
        AVG(order_total) AS avg_order_value
    FROM {{ ref('stg_operations__orders') }}
    WHERE order_status NOT IN ('cancelled', 'returned')
    GROUP BY customer_id
),

-- Marketing engagement
marketing_engagement AS (
    SELECT
        account_id,
        COUNT(DISTINCT campaign_id) AS campaigns_engaged,
        MAX(activity_date) AS last_marketing_activity
    FROM {{ source('crm', 'campaign_members') }}
    WHERE responded = TRUE
    GROUP BY account_id
),

-- Support cases
support_summary AS (
    SELECT
        account_id,
        COUNT(*) AS total_cases,
        SUM(CASE WHEN status = 'Open' THEN 1 ELSE 0 END) AS open_cases,
        AVG(resolution_time_hours) AS avg_resolution_time
    FROM {{ source('crm', 'cases') }}
    GROUP BY account_id
),

customer_360 AS (
    SELECT
        -- Customer Identity
        ca.account_id,
        ca.account_name,
        ca.account_type,
        ca.industry,

        -- Company Profile
        ca.annual_revenue,
        ca.number_of_employees,
        ca.billing_country,

        -- Financial Profile
        ar.credit_limit,
        ar.payment_terms,
        ar.current_balance,
        ar.last_payment_date,

        -- Order Metrics
        COALESCE(os.total_orders, 0) AS total_orders,
        COALESCE(os.lifetime_value, 0) AS lifetime_value,
        os.first_order_date,
        os.last_order_date,
        os.avg_order_value,

        -- Marketing Engagement
        COALESCE(me.campaigns_engaged, 0) AS campaigns_engaged,
        me.last_marketing_activity,

        -- Support Metrics
        COALESCE(ss.total_cases, 0) AS total_support_cases,
        COALESCE(ss.open_cases, 0) AS open_support_cases,
        ss.avg_resolution_time,

        -- Calculated Fields
        CASE
            WHEN os.lifetime_value >= 100000 THEN 'Enterprise'
            WHEN os.lifetime_value >= 25000 THEN 'Mid-Market'
            WHEN os.lifetime_value >= 5000 THEN 'SMB'
            ELSE 'Starter'
        END AS customer_tier,

        DATE_DIFF(CURRENT_DATE(), os.last_order_date, DAY) AS days_since_last_order,

        -- Health Score (0-100)
        LEAST(100, GREATEST(0,
            50
            + (CASE WHEN os.total_orders >= 10 THEN 15 ELSE os.total_orders * 1.5 END)
            + (CASE WHEN ss.open_cases = 0 THEN 20 ELSE -ss.open_cases * 5 END)
            + (CASE WHEN me.campaigns_engaged >= 3 THEN 15 ELSE me.campaigns_engaged * 5 END)
        )) AS health_score,

        -- Environment metadata
        '{{ var("env") }}' AS _dbt_environment

    FROM crm_accounts ca
    LEFT JOIN ar_customers ar ON ca.account_id = ar.customer_id
    LEFT JOIN order_summary os ON ca.account_id = os.customer_id
    LEFT JOIN marketing_engagement me ON ca.account_id = me.account_id
    LEFT JOIN support_summary ss ON ca.account_id = ss.account_id
)

SELECT * FROM customer_360
