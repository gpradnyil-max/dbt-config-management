{{
    config(
        materialized='view',
        tags=['finance', 'gl']
    )
}}

/*
  Staging model for General Ledger Accounts
  ==========================================
  Demonstrates environment-aware source resolution.
  The source() macro automatically resolves to the correct project/dataset
  based on the current environment configuration.
*/

WITH source AS (
    SELECT * FROM {{ source('finance', 'gl_accounts') }}
),

renamed AS (
    SELECT
        -- Primary Key
        account_id,

        -- Account Details
        account_code,
        account_name,
        account_type,
        account_subtype,

        -- Hierarchy
        parent_account_id,
        account_level,
        is_summary_account,

        -- Classification
        financial_statement_section,
        report_group,
        cost_center_required,

        -- Status
        is_active,
        effective_start_date,
        effective_end_date,

        -- Audit
        created_at,
        updated_at,
        _loaded_at,

        -- Environment metadata (for debugging)
        '{{ var("env") }}' AS _dbt_environment,
        '{{ get_env_project_id() }}' AS _target_project

    FROM source
    WHERE is_active = TRUE
        OR effective_end_date > CURRENT_DATE()
)

SELECT * FROM renamed
