{{
    config(
        materialized='view',
        tags=['crm', 'sales']
    )
}}

/*
  Staging model for CRM Opportunities
  ====================================
  Shows multi-source reference within same domain.
*/

WITH opportunities AS (
    SELECT * FROM {{ source('crm', 'opportunities') }}
),

stages AS (
    SELECT * FROM {{ source('crm', 'opportunity_stages') }}
),

current_stage AS (
    SELECT
        opportunity_id,
        stage_name,
        entered_at,
        ROW_NUMBER() OVER (
            PARTITION BY opportunity_id
            ORDER BY entered_at DESC
        ) AS rn
    FROM stages
),

renamed AS (
    SELECT
        -- Primary Key
        o.id AS opportunity_id,

        -- Related Objects
        o.account_id,
        o.contact_id,
        o.owner_id,
        o.campaign_id,

        -- Opportunity Details
        o.name AS opportunity_name,
        o.description,
        o.type AS opportunity_type,
        o.lead_source,

        -- Stage
        o.stage_name,
        cs.entered_at AS stage_entered_at,
        o.probability,
        o.forecast_category,

        -- Amounts
        o.amount,
        o.expected_revenue,
        o.currency_iso_code,

        -- Dates
        o.close_date,
        o.created_date,
        o.last_modified_date,

        -- Flags
        o.is_closed,
        o.is_won,
        CASE
            WHEN o.is_won THEN 'Closed Won'
            WHEN o.is_closed AND NOT o.is_won THEN 'Closed Lost'
            ELSE 'Open'
        END AS opportunity_status,

        -- Audit
        o._fivetran_synced AS _loaded_at

    FROM opportunities o
    LEFT JOIN current_stage cs
        ON o.id = cs.opportunity_id
        AND cs.rn = 1
    WHERE NOT o.is_deleted
)

SELECT * FROM renamed
