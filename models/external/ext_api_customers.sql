{{
    config(
        materialized='table',
        dataset_type='external',
        tags=['external', 'api', 'customer']
    )
}}

/*
  EXTERNAL: Customer API Export
  ===============================
  This model generates data for external API consumption.
  Designed for partner integrations and external systems.

  Dataset Routing: EXTERNAL dataset (e.g., dev2_external, prod_external)

  API Endpoint: /api/v1/customers
  Access Level: Partner
*/

WITH customer_source AS (
    SELECT * FROM {{ ref('int_customer_data_product') }}
),

api_export AS (
    SELECT
        -- API Response Fields
        customer_id AS id,
        customer_name AS name,
        customer_type AS type,
        industry,

        -- Tier Information
        customer_tier AS tier,
        engagement_score AS score,

        -- Status
        is_active_customer AS is_active,
        customer_status AS status,

        -- API Metadata
        STRUCT(
            _product_generated_at AS generated_at,
            '{{ var("env") }}' AS environment,
            'v1' AS api_version
        ) AS _metadata

    FROM customer_source
    WHERE is_active_customer = TRUE  -- Only active customers in API
)

SELECT * FROM api_export
