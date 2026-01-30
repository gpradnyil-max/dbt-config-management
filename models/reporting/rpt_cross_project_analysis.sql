{{
    config(
        materialized='table',
        tags=['reporting', 'cross-project', 'advanced']
    )
}}

/*
  Report: Cross-Project Analysis
  ================================
  This model demonstrates ADVANCED cross-project querying patterns:
  1. Using custom macros for dynamic project resolution
  2. Direct cross-project table references
  3. Environment-specific overrides
  4. GCS external table integration

  IMPORTANT: This shows how to handle tables that aren't defined
  as sources but need environment-aware project resolution.
*/

-- Example 1: Using the cross_project_ref macro for dynamic resolution
WITH finance_summary AS (
    SELECT
        fiscal_period,
        SUM(amount) AS total_amount
    FROM {{ cross_project_ref('finance_project', 'finance_dataset', 'gl_summary') }}
    GROUP BY fiscal_period
),

-- Example 2: Environment-conditional project selection
regional_data AS (
    {% if is_production() %}
    -- Production: Use consolidated production project
    SELECT * FROM `mycompany-prod-consolidated.analytics.regional_metrics`
    {% elif is_uat() %}
    -- UAT: Use UAT-specific project
    SELECT * FROM `mycompany-uat-analytics.analytics.regional_metrics`
    {% else %}
    -- Dev environments: Use dev project with environment prefix
    SELECT * FROM `{{ get_env_project_id() }}.{{ get_env_dataset_prefix() }}_analytics.regional_metrics`
    {% endif %}
),

-- Example 3: Dynamic table selection based on environment config
cross_project_customers AS (
    SELECT
        c.customer_id,
        c.customer_name,
        c.region,
        o.total_orders,
        o.total_revenue
    FROM {{ cross_project_ref('crm_project', 'crm_dataset', 'customers') }} c
    LEFT JOIN (
        SELECT
            customer_id,
            COUNT(*) AS total_orders,
            SUM(order_total) AS total_revenue
        FROM {{ cross_project_ref('operations_project', 'operations_dataset', 'orders') }}
        GROUP BY customer_id
    ) o ON c.customer_id = o.customer_id
),

-- Example 4: Using GCS bucket reference for external data
external_enrichment AS (
    SELECT
        customer_id,
        enrichment_data
    FROM EXTERNAL_QUERY(
        "{{ get_env_project_id() }}.us.external_connection",
        "SELECT * FROM external_source"
    )
),

-- Example 5: Multi-environment source override demonstration
{% set env_config = get_env_config() %}
{% set finance_project = get_source_project('finance_project') %}

finance_with_override AS (
    -- This will use environment-specific project override if defined
    -- e.g., UAT might point to 'mycompany-finance-uat' instead of 'mycompany-finance-dev'
    SELECT
        *,
        '{{ finance_project }}' AS resolved_project
    FROM `{{ finance_project }}.{{ var('source_projects')['finance_dataset'] }}.transactions`
    WHERE transaction_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY)
),

final AS (
    SELECT
        cpc.customer_id,
        cpc.customer_name,
        cpc.region,
        cpc.total_orders,
        cpc.total_revenue,

        -- Metadata for debugging/auditing
        '{{ var("env") }}' AS environment,
        '{{ get_env_project_id() }}' AS target_project,
        '{{ get_env_gcs_bucket() }}' AS gcs_bucket,
        '{{ finance_project }}' AS finance_source_project,
        CURRENT_TIMESTAMP() AS _generated_at

    FROM cross_project_customers cpc
)

SELECT * FROM final
