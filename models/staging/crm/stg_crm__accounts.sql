{{
    config(
        materialized='view',
        tags=['crm', 'core']
    )
}}

/*
  Staging model for CRM Accounts
  ===============================
  Demonstrates source reference from CRM project.
*/

WITH source AS (
    SELECT * FROM {{ source('crm', 'accounts') }}
),

renamed AS (
    SELECT
        -- Primary Key
        id AS account_id,

        -- Account Info
        name AS account_name,
        type AS account_type,
        industry,
        annual_revenue,
        number_of_employees,

        -- Address
        billing_street,
        billing_city,
        billing_state,
        billing_postal_code,
        billing_country,

        -- Ownership
        owner_id,
        parent_id AS parent_account_id,

        -- Status
        is_deleted,
        CASE
            WHEN is_deleted THEN 'Deleted'
            WHEN type = 'Customer' THEN 'Active Customer'
            WHEN type = 'Prospect' THEN 'Prospect'
            ELSE 'Other'
        END AS account_status,

        -- Dates
        created_date,
        last_modified_date,
        last_activity_date,
        _fivetran_synced AS _loaded_at

    FROM source
    WHERE NOT is_deleted
)

SELECT * FROM renamed
