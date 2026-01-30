{{
    config(
        materialized='incremental',
        unique_key='journal_entry_id',
        partition_by={
            'field': 'transaction_date',
            'data_type': 'date',
            'granularity': 'month'
        },
        cluster_by=['account_id', 'cost_center'],
        tags=['finance', 'gl', 'incremental']
    )
}}

/*
  Staging model for GL Journal Entries with Lines
  =================================================
  Demonstrates:
  - Incremental loading with partition pruning
  - Environment-specific GCS bucket reference
  - Cross-project source joins
*/

WITH journal_entries AS (
    SELECT * FROM {{ source('finance', 'gl_journal_entries') }}
    {% if is_incremental() %}
    WHERE _loaded_at > (SELECT MAX(_loaded_at) FROM {{ this }})
    {% endif %}
),

journal_lines AS (
    SELECT * FROM {{ source('finance', 'gl_journal_lines') }}
    {% if is_incremental() %}
    WHERE _loaded_at > (SELECT MAX(_loaded_at) FROM {{ this }})
    {% endif %}
),

accounts AS (
    SELECT
        account_id,
        account_code,
        account_name,
        account_type
    FROM {{ ref('stg_finance__gl_accounts') }}
),

joined AS (
    SELECT
        -- Entry Header
        je.journal_entry_id,
        je.journal_batch_id,
        je.entry_type,
        je.transaction_date,
        je.posting_date,
        je.period_name,
        je.description AS entry_description,
        je.source_system,
        je.source_document_id,

        -- Line Details
        jl.line_number,
        jl.account_id,
        a.account_code,
        a.account_name,
        a.account_type,
        jl.cost_center,
        jl.project_id,

        -- Amounts
        jl.entered_debit,
        jl.entered_credit,
        jl.accounted_debit,
        jl.accounted_credit,
        jl.entered_currency,
        jl.exchange_rate,

        -- Line Description
        jl.line_description,

        -- Audit
        je.created_by,
        je.approved_by,
        je.created_at,
        je._loaded_at,

        -- Environment Context
        '{{ var("env") }}' AS _dbt_environment,
        '{{ get_env_gcs_bucket() }}' AS _env_gcs_bucket

    FROM journal_entries je
    INNER JOIN journal_lines jl
        ON je.journal_entry_id = jl.journal_entry_id
    LEFT JOIN accounts a
        ON jl.account_id = a.account_id
)

SELECT * FROM joined
