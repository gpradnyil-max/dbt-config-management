{{
    config(
        materialized='incremental',
        unique_key='event_id',
        dataset_type='interface',
        partition_by={
            'field': 'event_date',
            'data_type': 'date',
            'granularity': 'day'
        },
        tags=['interface', 'event-stream', 'orders']
    )
}}

/*
  INTERFACE: Order Events Stream
  ================================
  Standardized event stream for order lifecycle events.
  Used by downstream systems for real-time processing.

  Dataset Routing: INTERFACE dataset (e.g., uat1_interface)

  Event Types:
  - order_created
  - order_updated
  - order_shipped
  - order_delivered
  - order_cancelled
*/

WITH order_source AS (
    SELECT * FROM {{ ref('stg_operations__orders') }}
    {% if is_incremental() %}
    WHERE updated_at > (SELECT MAX(event_timestamp) FROM {{ this }})
    {% endif %}
),

order_events AS (
    SELECT
        -- Event Identity
        {{ dbt_utils.generate_surrogate_key(['order_id', 'order_status', 'updated_at']) }} AS event_id,

        -- Event Details
        'order_' || LOWER(REPLACE(order_status, ' ', '_')) AS event_type,
        order_id AS entity_id,
        'order' AS entity_type,

        -- Event Timestamp
        updated_at AS event_timestamp,
        DATE(updated_at) AS event_date,

        -- Event Payload
        TO_JSON_STRING(STRUCT(
            order_id,
            customer_id,
            order_status,
            order_total,
            currency_code
        )) AS event_payload,

        -- Metadata
        CURRENT_TIMESTAMP() AS _processed_at,
        '{{ var("env") }}' AS _environment,
        '{{ get_interface_dataset() }}' AS _target_dataset

    FROM order_source
)

SELECT * FROM order_events
