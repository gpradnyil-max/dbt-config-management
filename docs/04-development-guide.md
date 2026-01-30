# Development Guide

## Document Information

| Attribute | Value |
|-----------|-------|
| Document Type | Developer Guide |
| Version | 1.0 |
| Last Updated | 2024 |

---

## 1. Overview

This guide provides instructions for developers working on the multi-source dbt project, including setup, workflows, and best practices.

---

## 2. Prerequisites

### 2.1 Required Tools

| Tool | Version | Purpose |
|------|---------|---------|
| Python | 3.9+ | dbt runtime |
| dbt-bigquery | 1.6+ | BigQuery adapter |
| Google Cloud SDK | Latest | BigQuery authentication |
| Git | Latest | Version control |

### 2.2 Installation

```bash
# Create virtual environment
python -m venv venv
source venv/bin/activate  # Linux/Mac
# or: venv\Scripts\activate  # Windows

# Install dbt
pip install dbt-bigquery

# Verify installation
dbt --version

# Install Google Cloud SDK (if not installed)
# https://cloud.google.com/sdk/docs/install
```

### 2.3 Authentication Setup

```bash
# For development (OAuth)
gcloud auth application-default login

# Verify access
bq ls --project_id=mycompany-dev-001
```

---

## 3. Project Setup

### 3.1 Clone Repository

```bash
git clone <repository-url>
cd dbt-config-management
```

### 3.2 Configure Profiles

Option 1: Use project profiles.yml (recommended for this project):

```bash
# Set profiles directory to current project
export DBT_PROFILES_DIR=$(pwd)
```

Option 2: Copy to ~/.dbt/:

```bash
cp profiles.yml ~/.dbt/profiles.yml
```

### 3.3 Install Dependencies

```bash
dbt deps
```

### 3.4 Verify Setup

```bash
# Test connection
dbt debug --target dev1

# Parse project
dbt parse
```

---

## 4. Development Workflow

### 4.1 Standard Development Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                    DEVELOPMENT WORKFLOW                              │
└─────────────────────────────────────────────────────────────────────┘

  1. Create Branch     2. Develop          3. Test             4. PR
  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
  │ feature/    │ ─▶ │ Write/Edit  │ ─▶ │ dbt run     │ ─▶ │ Create PR   │
  │ TICKET-123  │    │ Models      │    │ dbt test    │    │ Code Review │
  └─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘
                           │
                           ▼
                    ┌─────────────┐
                    │ dbt compile │
                    │ (check SQL) │
                    └─────────────┘
```

### 4.2 Branch Naming

| Type | Pattern | Example |
|------|---------|---------|
| Feature | `feature/TICKET-description` | `feature/JIRA-123-add-marketing-source` |
| Bugfix | `bugfix/TICKET-description` | `bugfix/JIRA-456-fix-customer-join` |
| Hotfix | `hotfix/TICKET-description` | `hotfix/JIRA-789-prod-data-fix` |

### 4.3 Development Commands

```bash
# Start development (always specify environment)
export DBT_TARGET=dev1
export DBT_ENV=dev1

# Compile to check SQL syntax
dbt compile --target $DBT_TARGET --vars "{env: $DBT_ENV}" --select my_model

# Run single model
dbt run --target $DBT_TARGET --vars "{env: $DBT_ENV}" --select my_model

# Run model with upstream dependencies
dbt run --target $DBT_TARGET --vars "{env: $DBT_ENV}" --select +my_model

# Run model with downstream dependents
dbt run --target $DBT_TARGET --vars "{env: $DBT_ENV}" --select my_model+

# Run tests for a model
dbt test --target $DBT_TARGET --vars "{env: $DBT_ENV}" --select my_model
```

---

## 5. Creating Models

### 5.1 Staging Model Template

```sql
-- models/staging/{domain}/stg_{domain}__{table}.sql
{{
    config(
        materialized='view',
        tags=['{domain}', '{feature}']
    )
}}

/*
  Staging model for {Table Description}
  Source: {source_system}
*/

WITH source AS (
    SELECT * FROM {{ source('{domain}', '{table}') }}
),

renamed AS (
    SELECT
        -- Primary Key
        id AS {table}_id,

        -- Attributes
        column_a,
        column_b,

        -- Timestamps
        created_at,
        updated_at,

        -- Environment metadata
        '{{ var("env") }}' AS _dbt_environment

    FROM source
    WHERE NOT is_deleted  -- Example filter
)

SELECT * FROM renamed
```

### 5.2 Intermediate Model Template

```sql
-- models/intermediate/int_{business_concept}.sql
{{
    config(
        materialized='table',
        tags=['intermediate', '{feature}']
    )
}}

/*
  Intermediate: {Business Concept}
  Combines data from: {list sources}
*/

WITH {source_a} AS (
    SELECT * FROM {{ ref('stg_{domain_a}__{table_a}') }}
),

{source_b} AS (
    SELECT * FROM {{ ref('stg_{domain_b}__{table_b}') }}
),

joined AS (
    SELECT
        a.id,
        a.attribute_1,
        b.attribute_2,
        -- Calculated fields
        a.value + b.value AS total_value
    FROM {source_a} a
    LEFT JOIN {source_b} b ON a.id = b.foreign_key
),

final AS (
    SELECT
        *,
        '{{ var("env") }}' AS _dbt_environment
    FROM joined
)

SELECT * FROM final
```

### 5.3 Mart Model Template

```sql
-- models/marts/mart_{business_area}.sql
{{
    config(
        materialized='table',
        partition_by={
            'field': 'date_column',
            'data_type': 'date',
            'granularity': 'month'
        },
        cluster_by=['dimension_1', 'dimension_2'],
        tags=['mart', '{business_area}']
    )
}}

/*
  Mart: {Business Area} Metrics
  Aggregates: {what it aggregates}
  Grain: {grain of the table}
*/

WITH source_data AS (
    SELECT * FROM {{ ref('int_{intermediate_model}') }}
),

aggregated AS (
    SELECT
        -- Dimensions
        dimension_1,
        dimension_2,
        date_column,

        -- Metrics
        COUNT(*) AS record_count,
        SUM(value) AS total_value,
        AVG(value) AS avg_value

    FROM source_data
    GROUP BY 1, 2, 3
),

final AS (
    SELECT
        *,
        '{{ var("env") }}' AS _dbt_environment,
        CURRENT_TIMESTAMP() AS _generated_at
    FROM aggregated
)

SELECT * FROM final
```

---

## 6. Testing

### 6.1 Test Types

| Type | Purpose | Location |
|------|---------|----------|
| Schema tests | Column-level validation | `_*__models.yml` |
| Data tests | Custom SQL assertions | `tests/` directory |
| Source freshness | Data recency checks | `_*__sources.yml` |

### 6.2 Schema Tests

```yaml
# models/staging/{domain}/_{domain}__models.yml
version: 2

models:
  - name: stg_{domain}__{table}
    description: "Model description"
    columns:
      - name: id
        description: "Primary key"
        tests:
          - unique
          - not_null

      - name: status
        tests:
          - accepted_values:
              values: ['active', 'inactive', 'pending']

      - name: foreign_key_id
        tests:
          - relationships:
              to: ref('other_model')
              field: id
```

### 6.3 Custom Data Tests

```sql
-- tests/assert_positive_revenue.sql
-- Test that revenue is always positive

SELECT *
FROM {{ ref('mart_executive_dashboard') }}
WHERE gross_revenue < 0
```

### 6.4 Running Tests

```bash
# Run all tests
dbt test --target dev1 --vars '{env: dev1}'

# Run tests for specific model
dbt test --target dev1 --vars '{env: dev1}' --select stg_finance__gl_accounts

# Run only schema tests
dbt test --target dev1 --vars '{env: dev1}' --select test_type:schema_change

# Run only data tests
dbt test --target dev1 --vars '{env: dev1}' --select test_type:data
```

---

## 7. Using Macros

### 7.1 Environment Macros

```sql
-- Get current environment
'{{ var("env") }}'  -- Returns: 'dev1', 'uat1', 'prod', etc.

-- Get environment configuration
{{ get_env_project_id() }}      -- Returns: 'mycompany-dev-001'
{{ get_env_dataset_prefix() }}  -- Returns: 'dev1'
{{ get_env_gcs_bucket() }}      -- Returns: 'gs://mycompany-dev1-data'

-- Check environment type
{% if is_production() %}
    -- Production-only logic
{% elif is_uat() %}
    -- UAT logic
{% else %}
    -- Dev logic
{% endif %}
```

### 7.2 Source Macros

```sql
-- Standard source reference
{{ source('finance', 'gl_accounts') }}

-- Cross-project reference (for non-source tables)
{{ cross_project_ref('finance_project', 'finance_dataset', 'custom_table') }}

-- Get resolved source project
{{ get_source_project('finance_project') }}

-- Union multiple source tables
{{ union_sources('crm', ['contacts_us', 'contacts_eu', 'contacts_apac']) }}

-- Incremental source loading with partition pruning
{{ incremental_source_load('finance', 'transactions', 'transaction_date', 7) }}
```

### 7.3 Creating Custom Macros

```sql
-- macros/custom_macros.sql

{% macro my_custom_macro(param1, param2='default') %}
    {#-
      Description of what this macro does.

      Args:
        param1: Description
        param2: Description (default: 'default')

      Returns:
        Description of return value
    -#}

    {%- set result = param1 ~ '_' ~ param2 -%}
    {{ return(result) }}
{% endmacro %}
```

---

## 8. Incremental Models

### 8.1 Basic Incremental Pattern

```sql
{{
    config(
        materialized='incremental',
        unique_key='id',
        incremental_strategy='merge'
    )
}}

SELECT *
FROM {{ source('domain', 'table') }}

{% if is_incremental() %}
WHERE updated_at > (SELECT MAX(updated_at) FROM {{ this }})
{% endif %}
```

### 8.2 Partitioned Incremental Model

```sql
{{
    config(
        materialized='incremental',
        unique_key='id',
        partition_by={
            'field': 'created_date',
            'data_type': 'date',
            'granularity': 'day'
        },
        cluster_by=['customer_id'],
        incremental_strategy='insert_overwrite'
    )
}}

SELECT *
FROM {{ source('domain', 'table') }}

{% if is_incremental() %}
WHERE created_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 3 DAY)
{% endif %}
```

### 8.3 Full Refresh

```bash
# Force full refresh of incremental models
dbt run --target dev1 --vars '{env: dev1}' --full-refresh --select my_incremental_model
```

---

## 9. Documentation

### 9.1 Model Documentation

```yaml
# _{domain}__models.yml
version: 2

models:
  - name: model_name
    description: |
      Multi-line description of the model.

      **Purpose**: What business question does this answer?

      **Grain**: One row per {entity}

      **Update Frequency**: Daily

      **Sources**:
      - source_1
      - source_2

    columns:
      - name: column_name
        description: "Column description"
```

### 9.2 Generating Documentation

```bash
# Generate docs
dbt docs generate --target dev1 --vars '{env: dev1}'

# Serve docs locally
dbt docs serve --port 8080
```

---

## 10. Debugging

### 10.1 Compile to See Generated SQL

```bash
# Compile specific model
dbt compile --target dev1 --vars '{env: dev1}' --select my_model

# View compiled SQL
cat target/compiled/multi_source_analytics/models/path/to/my_model.sql
```

### 10.2 Debug Macros

```sql
-- Add debug output in model
{{ log("Debug: env = " ~ var('env'), info=true) }}
{{ log("Debug: project = " ~ get_env_project_id(), info=true) }}

-- Or use the built-in macro
{{ log_env_info() }}
```

### 10.3 Run with Debug Logging

```bash
dbt --debug run --target dev1 --vars '{env: dev1}' --select my_model
```

### 10.4 Common Issues

| Issue | Cause | Solution |
|-------|-------|----------|
| `Compilation Error: 'var' is undefined` | Missing variable | Check `dbt_project.yml` vars |
| `Database Error: Not found` | Wrong project/dataset | Verify environment config |
| `Dependency Error` | Missing upstream model | Run with `+model` selector |
| `Permission denied` | Missing BigQuery access | Check service account |

---

## 11. Best Practices

### 11.1 Coding Standards

1. **Always include environment metadata** in models:
   ```sql
   '{{ var("env") }}' AS _dbt_environment
   ```

2. **Use CTEs** for readability:
   ```sql
   WITH source AS (...),
   transformed AS (...),
   final AS (...)
   SELECT * FROM final
   ```

3. **Document complex logic** with comments:
   ```sql
   -- Calculate health score: Base 50 + order bonus + support penalty
   50 + order_bonus - support_penalty AS health_score
   ```

4. **Use meaningful aliases**:
   ```sql
   FROM customers c
   INNER JOIN orders o ON c.id = o.customer_id
   ```

### 11.2 Performance Guidelines

1. **Partition large tables** by date
2. **Cluster** by frequently filtered columns
3. **Use incremental models** for fact tables
4. **Avoid SELECT *** in production models
5. **Limit** data in development with sampling

### 11.3 Testing Guidelines

1. **Every primary key** should have `unique` and `not_null` tests
2. **Every foreign key** should have `relationships` test
3. **Add custom tests** for critical business logic
4. **Run tests** before every PR

---

## 12. Quick Reference

### 12.1 Common Commands

```bash
# Setup
dbt deps                    # Install packages
dbt debug                   # Test connection

# Development
dbt compile --select model  # Check SQL
dbt run --select model      # Run model
dbt run --select +model     # Run with upstream
dbt run --select model+     # Run with downstream
dbt run --full-refresh      # Full refresh incremental

# Testing
dbt test                    # Run all tests
dbt test --select model     # Test specific model
dbt source freshness        # Check source freshness

# Documentation
dbt docs generate           # Generate docs
dbt docs serve              # View docs locally

# Cleanup
dbt clean                   # Remove target/
```

### 12.2 Selector Syntax

| Selector | Meaning |
|----------|---------|
| `model_name` | Specific model |
| `+model_name` | Model and all upstream |
| `model_name+` | Model and all downstream |
| `+model_name+` | Model and all dependencies |
| `tag:finance` | All models with tag |
| `source:domain` | All sources in domain |
| `path:models/marts` | All models in path |

### 12.3 Environment Quick Reference

```bash
# Development
dbt run --target dev1 --vars '{env: dev1}'

# UAT
dbt run --target uat1 --vars '{env: uat1}'

# Production
dbt run --target prod --vars '{env: prod}'
```

---

## 13. Related Documentation

| Document | Description |
|----------|-------------|
| [01-architecture-overview.md](01-architecture-overview.md) | System architecture |
| [02-source-management.md](02-source-management.md) | Source configuration |
| [03-environment-configuration.md](03-environment-configuration.md) | Environment setup |
