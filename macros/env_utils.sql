/*
  Environment Utility Macros
  ==========================
  These macros provide environment-aware configuration resolution
  for multi-source, multi-environment dbt projects.

  DATASET TYPES (5 per environment):
    - INTERNAL:   Raw staging, intermediate transformations
    - INTERFACE:  Data contracts, shared data products
    - ANALYSIS:   Business marts, reporting, analytics
    - TEST:       Testing schemas, data quality
    - EXTERNAL:   External-facing data, exports, APIs
*/

-- ============================================================
-- CORE ENVIRONMENT GETTERS
-- ============================================================

-- Get current environment configuration (full object)
{% macro get_env_config() %}
    {{ return(var('environments')[var('env')]) }}
{% endmacro %}

-- Get current environment name
{% macro get_env_name() %}
    {{ return(var('env')) }}
{% endmacro %}

-- Get current environment's project ID
{% macro get_env_project_id() %}
    {{ return(var('environments')[var('env')]['project_id']) }}
{% endmacro %}

-- Get current environment's prefix (e.g., 'dev1', 'uat2', 'prod')
{% macro get_env_prefix() %}
    {{ return(var('environments')[var('env')]['env_prefix']) }}
{% endmacro %}

-- Get current environment's GCS bucket
{% macro get_env_gcs_bucket() %}
    {{ return(var('environments')[var('env')]['gcs_bucket']) }}
{% endmacro %}


-- ============================================================
-- DATASET TYPE GETTERS
-- ============================================================

-- Get all datasets for current environment
{% macro get_env_datasets() %}
    {{ return(var('environments')[var('env')]['datasets']) }}
{% endmacro %}

-- Get specific dataset by type for current environment
-- dataset_type: 'internal', 'interface', 'analysis', 'test', 'external'
{% macro get_env_dataset(dataset_type) %}
    {%- set datasets = var('environments')[var('env')]['datasets'] -%}
    {%- if dataset_type in datasets -%}
        {{ return(datasets[dataset_type]) }}
    {%- else -%}
        {{ exceptions.raise_compiler_error("Invalid dataset_type: '" ~ dataset_type ~ "'. Valid types are: internal, interface, analysis, test, external") }}
    {%- endif -%}
{% endmacro %}

-- Get INTERNAL dataset for current environment
{% macro get_internal_dataset() %}
    {{ return(get_env_dataset('internal')) }}
{% endmacro %}

-- Get INTERFACE dataset for current environment
{% macro get_interface_dataset() %}
    {{ return(get_env_dataset('interface')) }}
{% endmacro %}

-- Get ANALYSIS dataset for current environment
{% macro get_analysis_dataset() %}
    {{ return(get_env_dataset('analysis')) }}
{% endmacro %}

-- Get TEST dataset for current environment
{% macro get_test_dataset() %}
    {{ return(get_env_dataset('test')) }}
{% endmacro %}

-- Get EXTERNAL dataset for current environment
{% macro get_external_dataset() %}
    {{ return(get_env_dataset('external')) }}
{% endmacro %}

-- Get list of all dataset types
{% macro get_dataset_types() %}
    {{ return(var('dataset_types')) }}
{% endmacro %}


-- ============================================================
-- SCHEMA GENERATION (CRITICAL FOR MULTI-DATASET ROUTING)
-- ============================================================

-- Custom schema generation that routes to the correct dataset
-- based on the model's dataset_type configuration
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set env_config = var('environments')[var('env')] -%}
    {%- set datasets = env_config['datasets'] -%}

    {#- Get dataset_type from model config, default to 'internal' -#}
    {%- set dataset_type = node.config.get('dataset_type', 'internal') -%}

    {#- Get the base dataset for this type -#}
    {%- set base_dataset = datasets.get(dataset_type, datasets['internal']) -%}

    {#- If custom schema is provided, append it to base dataset -#}
    {%- if custom_schema_name is none -%}
        {{ base_dataset }}
    {%- else -%}
        {{ base_dataset }}_{{ custom_schema_name }}
    {%- endif -%}
{%- endmacro %}

-- Alternative: Generate full dataset name with explicit dataset type
{% macro get_full_dataset_name(dataset_type, schema_suffix=none) %}
    {%- set base_dataset = get_env_dataset(dataset_type) -%}
    {%- if schema_suffix is none -%}
        {{ return(base_dataset) }}
    {%- else -%}
        {{ return(base_dataset ~ '_' ~ schema_suffix) }}
    {%- endif -%}
{% endmacro %}


-- ============================================================
-- SOURCE PROJECT RESOLUTION
-- ============================================================

-- Get source project with environment override support
{% macro get_source_project(source_key) %}
    {%- set env_config = var('environments')[var('env')] -%}
    {%- set overrides = env_config.get('source_project_overrides', {}) -%}

    {%- if source_key in overrides -%}
        {{ return(overrides[source_key]) }}
    {%- else -%}
        {{ return(var('source_projects')[source_key]) }}
    {%- endif -%}
{% endmacro %}

-- Get source dataset (not environment-specific)
{% macro get_source_dataset(dataset_key) %}
    {{ return(var('source_projects')[dataset_key]) }}
{% endmacro %}


-- ============================================================
-- ENVIRONMENT TYPE CHECKS
-- ============================================================

-- Check if running in production
{% macro is_production() %}
    {{ return(var('env') == 'prod') }}
{% endmacro %}

-- Check if running in UAT (any UAT environment)
{% macro is_uat() %}
    {{ return(var('env').startswith('uat')) }}
{% endmacro %}

-- Check if running in development (dev or cdev)
{% macro is_development() %}
    {{ return(var('env').startswith('dev') or var('env').startswith('cdev')) }}
{% endmacro %}

-- Check if running in CDEV specifically
{% macro is_cdev() %}
    {{ return(var('env').startswith('cdev')) }}
{% endmacro %}

-- Get environment type as string
{% macro get_env_type() %}
    {%- if is_production() -%}
        {{ return('production') }}
    {%- elif is_uat() -%}
        {{ return('uat') }}
    {%- elif is_cdev() -%}
        {{ return('cdev') }}
    {%- else -%}
        {{ return('development') }}
    {%- endif -%}
{% endmacro %}


-- ============================================================
-- UTILITY FUNCTIONS
-- ============================================================

-- Get list of all available environments
{% macro list_environments() %}
    {{ return(var('environments').keys() | list) }}
{% endmacro %}

-- Build fully qualified table reference: `project.dataset.table`
{% macro fq_ref(dataset_type, schema_name, table_name) %}
    {%- set project = get_env_project_id() -%}
    {%- set dataset = get_full_dataset_name(dataset_type, schema_name) -%}
    {{ return('`' ~ project ~ '.' ~ dataset ~ '.' ~ table_name ~ '`') }}
{% endmacro %}

-- Build fully qualified reference to another environment's table
{% macro fq_ref_env(env_name, dataset_type, schema_name, table_name) %}
    {%- set env_config = var('environments')[env_name] -%}
    {%- set project = env_config['project_id'] -%}
    {%- set base_dataset = env_config['datasets'][dataset_type] -%}
    {%- if schema_name is none -%}
        {%- set dataset = base_dataset -%}
    {%- else -%}
        {%- set dataset = base_dataset ~ '_' ~ schema_name -%}
    {%- endif -%}
    {{ return('`' ~ project ~ '.' ~ dataset ~ '.' ~ table_name ~ '`') }}
{% endmacro %}


-- ============================================================
-- DEBUGGING & LOGGING
-- ============================================================

-- Log current environment info (for debugging)
{% macro log_env_info() %}
    {{ log("", info=true) }}
    {{ log("╔══════════════════════════════════════════════════════════════╗", info=true) }}
    {{ log("║               ENVIRONMENT CONFIGURATION                       ║", info=true) }}
    {{ log("╠══════════════════════════════════════════════════════════════╣", info=true) }}
    {{ log("║ Environment:    " ~ var('env') | string | center(45) ~ "║", info=true) }}
    {{ log("║ Project ID:     " ~ get_env_project_id() | string | center(45) ~ "║", info=true) }}
    {{ log("║ Env Prefix:     " ~ get_env_prefix() | string | center(45) ~ "║", info=true) }}
    {{ log("║ GCS Bucket:     " ~ get_env_gcs_bucket() | string | center(45) ~ "║", info=true) }}
    {{ log("╠══════════════════════════════════════════════════════════════╣", info=true) }}
    {{ log("║                    DATASETS                                   ║", info=true) }}
    {{ log("╠══════════════════════════════════════════════════════════════╣", info=true) }}
    {{ log("║ INTERNAL:       " ~ get_internal_dataset() | string | center(45) ~ "║", info=true) }}
    {{ log("║ INTERFACE:      " ~ get_interface_dataset() | string | center(45) ~ "║", info=true) }}
    {{ log("║ ANALYSIS:       " ~ get_analysis_dataset() | string | center(45) ~ "║", info=true) }}
    {{ log("║ TEST:           " ~ get_test_dataset() | string | center(45) ~ "║", info=true) }}
    {{ log("║ EXTERNAL:       " ~ get_external_dataset() | string | center(45) ~ "║", info=true) }}
    {{ log("╚══════════════════════════════════════════════════════════════╝", info=true) }}
    {{ log("", info=true) }}
{% endmacro %}

-- Log dataset routing for a specific node (for debugging)
{% macro log_dataset_routing(node) %}
    {%- set dataset_type = node.config.get('dataset_type', 'internal') -%}
    {%- set schema = node.config.get('schema', 'default') -%}
    {{ log("Model: " ~ node.name, info=true) }}
    {{ log("  Dataset Type: " ~ dataset_type, info=true) }}
    {{ log("  Custom Schema: " ~ schema, info=true) }}
    {{ log("  Target Dataset: " ~ generate_schema_name(schema, node), info=true) }}
{% endmacro %}

-- Get summary of all datasets for documentation
{% macro get_datasets_summary() %}
    {%- set env_config = var('environments')[var('env')] -%}
    {%- set summary = {
        'environment': var('env'),
        'project_id': env_config['project_id'],
        'datasets': env_config['datasets']
    } -%}
    {{ return(summary) }}
{% endmacro %}
