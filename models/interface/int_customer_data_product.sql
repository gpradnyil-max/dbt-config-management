{{
    config(
        materialized='table',
        dataset_type='interface',
        tags=['interface', 'data-product', 'customer']
    )
}}

/*
  INTERFACE: Customer Data Product
  ==================================
  This model is a DATA PRODUCT exposed to downstream consumers.
  It follows a contract and is versioned.

  Dataset Routing: INTERFACE dataset (e.g., dev2_interface)

  Contract Version: 1.0
  Owner: Data Platform Team
  Consumers: Marketing, Sales, Support
*/

WITH customer_base AS (
    SELECT * FROM {{ ref('int_customer_360') }}
),

-- Apply data product transformations and standardizations
data_product AS (
    SELECT
        -- Primary Identifier
        account_id AS customer_id,

        -- Customer Profile (Standardized)
        account_name AS customer_name,
        account_type AS customer_type,
        industry,
        customer_tier,

        -- Financial Metrics
        COALESCE(lifetime_value, 0) AS lifetime_value_usd,
        COALESCE(total_orders, 0) AS total_order_count,

        -- Engagement Score (0-100 normalized)
        health_score AS engagement_score,

        -- Status Flags
        CASE
            WHEN total_orders > 0 THEN TRUE
            ELSE FALSE
        END AS is_active_customer,

        CASE
            WHEN days_since_last_order <= 90 THEN 'Active'
            WHEN days_since_last_order <= 180 THEN 'At Risk'
            WHEN days_since_last_order <= 365 THEN 'Dormant'
            ELSE 'Churned'
        END AS customer_status,

        -- Metadata (Data Product Standard)
        CURRENT_TIMESTAMP() AS _product_generated_at,
        '1.0' AS _product_version,
        '{{ var("env") }}' AS _environment,
        '{{ get_interface_dataset() }}' AS _dataset

    FROM customer_base
    WHERE account_id IS NOT NULL
)

SELECT * FROM data_product
