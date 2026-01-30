/*
  Source Utility Macros
  =====================
  Dynamic source resolution with environment-aware project/dataset mapping.
  Supports 50+ tables across multiple BigQuery projects.
*/

-- Dynamic source reference with environment-aware project resolution
{% macro env_source(source_name, table_name) %}
    {#-
      Returns a source reference that respects environment-specific
      project overrides defined in dbt_project.yml

      Usage: {{ env_source('finance', 'transactions') }}
    -#}
    {{ return(source(source_name, table_name)) }}
{% endmacro %}

-- Direct table reference bypassing source() for cross-project queries
{% macro cross_project_ref(project_key, dataset_key, table_name) %}
    {#-
      For cases where you need to reference tables that aren't defined as sources
      or need dynamic project resolution.

      Usage: {{ cross_project_ref('finance_project', 'finance_dataset', 'gl_accounts') }}
    -#}
    {%- set project = get_source_project(project_key) -%}
    {%- set dataset = get_source_dataset(dataset_key) -%}
    `{{ project }}.{{ dataset }}.{{ table_name }}`
{% endmacro %}

-- Build external table reference for GCS data
{% macro gcs_external_table(path_suffix, format='PARQUET') %}
    {#-
      Creates an external table reference pointing to GCS bucket.

      Usage: {{ gcs_external_table('raw/customers/*.parquet') }}
    -#}
    {%- set bucket = get_env_gcs_bucket() -%}
    EXTERNAL_TABLE(
        '{{ bucket }}/{{ path_suffix }}',
        format = '{{ format }}'
    )
{% endmacro %}

-- Generate source freshness query for monitoring
{% macro source_freshness_query(source_name, table_name, timestamp_column) %}
    SELECT
        '{{ source_name }}' as source_name,
        '{{ table_name }}' as table_name,
        MAX({{ timestamp_column }}) as max_loaded_at,
        CURRENT_TIMESTAMP() as checked_at,
        TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), MAX({{ timestamp_column }}), HOUR) as hours_since_update
    FROM {{ source(source_name, table_name) }}
{% endmacro %}

-- Macro to generate UNION ALL across multiple source tables
{% macro union_sources(source_name, table_list, id_column='id') %}
    {#-
      Union multiple tables from the same source.

      Usage: {{ union_sources('crm', ['contacts_us', 'contacts_eu', 'contacts_apac']) }}
    -#}
    {%- for table in table_list %}
    SELECT
        '{{ table }}' as _source_table,
        *
    FROM {{ source(source_name, table) }}
    {%- if not loop.last %}
    UNION ALL
    {%- endif %}
    {%- endfor %}
{% endmacro %}

-- Macro for incremental source loading with partition pruning
{% macro incremental_source_load(source_name, table_name, partition_column, lookback_days=3) %}
    {#-
      Loads source data with partition pruning for incremental models.

      Usage: {{ incremental_source_load('finance', 'transactions', 'transaction_date') }}
    -#}
    SELECT *
    FROM {{ source(source_name, table_name) }}
    WHERE {{ partition_column }} >= DATE_SUB(CURRENT_DATE(), INTERVAL {{ lookback_days }} DAY)
    {% if is_incremental() %}
        AND {{ partition_column }} > (SELECT MAX({{ partition_column }}) FROM {{ this }})
    {% endif %}
{% endmacro %}

-- Generate a list of all source tables for documentation
{% macro list_source_tables(source_name) %}
    {%- set source_node = graph.sources.values() | selectattr('source_name', 'equalto', source_name) | list -%}
    {%- set tables = [] -%}
    {%- for node in source_node -%}
        {%- do tables.append(node.name) -%}
    {%- endfor -%}
    {{ return(tables) }}
{% endmacro %}
