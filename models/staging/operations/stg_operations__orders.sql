{{
    config(
        materialized='incremental',
        unique_key='order_id',
        partition_by={
            'field': 'order_date',
            'data_type': 'date',
            'granularity': 'day'
        },
        cluster_by=['customer_id', 'order_status'],
        tags=['operations', 'orders', 'incremental']
    )
}}

/*
  Staging model for Operations Orders
  =====================================
  Demonstrates incremental model with partition pruning
  and environment-aware configuration.
*/

WITH source AS (
    SELECT * FROM {{ source('operations', 'orders') }}
    {% if is_incremental() %}
    WHERE updated_at > (SELECT MAX(updated_at) FROM {{ this }})
    {% endif %}
),

order_lines AS (
    SELECT
        order_id,
        COUNT(*) AS line_count,
        SUM(quantity) AS total_quantity,
        SUM(line_total) AS calculated_total
    FROM {{ source('operations', 'order_lines') }}
    GROUP BY order_id
),

renamed AS (
    SELECT
        -- Primary Key
        s.order_id,

        -- Customer
        s.customer_id,
        s.customer_email,
        s.customer_type,

        -- Order Details
        s.order_number,
        s.order_date,
        s.order_status,
        s.order_source,
        s.sales_channel,

        -- Line Summary
        ol.line_count,
        ol.total_quantity,

        -- Amounts
        s.subtotal,
        s.discount_amount,
        s.tax_amount,
        s.shipping_amount,
        s.order_total,
        ol.calculated_total,
        s.currency_code,

        -- Shipping
        s.shipping_method,
        s.shipping_address_id,

        -- Dates
        s.requested_ship_date,
        s.promised_delivery_date,
        s.actual_ship_date,
        s.actual_delivery_date,

        -- Audit
        s.created_at,
        s.updated_at,

        -- Environment Context
        '{{ var("env") }}' AS _dbt_environment,
        '{{ get_env_project_id() }}' AS _target_project

    FROM source s
    LEFT JOIN order_lines ol
        ON s.order_id = ol.order_id
)

SELECT * FROM renamed
