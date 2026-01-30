# Quick Reference & Cheat Sheet

## Document Information

| Attribute | Value |
|-----------|-------|
| Document Type | Quick Reference |
| Version | 2.0 |
| Last Updated | 2024 |

---

## 1. Multi-Dataset Quick Reference

### 1.1 Dataset Types (5 per environment)

| Type | Dataset Name | Purpose | Models |
|------|-------------|---------|--------|
| **INTERNAL** | `{env}_internal` | Staging, intermediate | `stg_*`, `int_*` |
| **INTERFACE** | `{env}_interface` | Data products, contracts | `*_product`, streams |
| **ANALYSIS** | `{env}_analysis` | Marts, reporting | `mart_*`, `rpt_*` |
| **TEST** | `{env}_test` | Testing, seeds | seeds, tests |
| **EXTERNAL** | `{env}_external` | API exports | `ext_*` |

### 1.2 Example: DEV2 Datasets

```
mycompany-dev-002.dev2_internal      ← Staging, Intermediate
mycompany-dev-002.dev2_interface     ← Data Products
mycompany-dev-002.dev2_analysis      ← Marts, Reporting
mycompany-dev-002.dev2_test          ← Testing, Seeds
mycompany-dev-002.dev2_external      ← API Exports
```

### 1.3 Model → Dataset Routing

| Model Directory | Dataset Type | Example Output |
|-----------------|--------------|----------------|
| `models/staging/` | internal | `dev2_internal_staging` |
| `models/intermediate/` | internal | `dev2_internal_intermediate` |
| `models/marts/` | analysis | `dev2_analysis_marts` |
| `models/reporting/` | analysis | `dev2_analysis_reporting` |
| `models/interface/` | interface | `dev2_interface_products` |
| `models/external/` | external | `dev2_external_exports` |

---

## 2. Common Changes Quick Guide

### 2.1 Add a New Environment with 5 Datasets

**File to modify:** `dbt_project.yml`

```yaml
vars:
  environments:
    newenv1:
      project_id: 'mycompany-newenv-001'
      env_prefix: 'newenv1'
      gcs_bucket: 'gs://mycompany-newenv1-data'
      datasets:
        internal: 'newenv1_internal'
        interface: 'newenv1_interface'
        analysis: 'newenv1_analysis'
        test: 'newenv1_test'
        external: 'newenv1_external'
      source_project_overrides: {}
```

**Also add to:** `profiles.yml`
```yaml
newenv1:
  type: bigquery
  project: mycompany-newenv-001
  dataset: newenv1_internal
  # ... other settings
```

---

### 2.2 Create a Model for Specific Dataset

**Route model to INTERFACE dataset:**

```sql
{{
    config(
        materialized='table',
        dataset_type='interface'    -- Add this line
    )
}}
SELECT * FROM {{ ref('source_model') }}
```

**Route model to EXTERNAL dataset:**

```sql
{{
    config(
        materialized='table',
        dataset_type='external'     -- Add this line
    )
}}
SELECT * FROM {{ ref('source_model') }}
```

---

### 2.3 Add a New Source Table

**Files to modify:**
1. `models/staging/{domain}/_{domain}__sources.yml`
2. Create: `models/staging/{domain}/stg_{domain}__{table}.sql`

```yaml
# Step 1: Add to sources YAML
tables:
  - name: new_table
    description: "New table description"
```

```sql
-- Step 2: Create staging model (goes to INTERNAL dataset)
{{ config(materialized='view') }}
SELECT * FROM {{ source('domain', 'new_table') }}
```

---

## 3. Macro Quick Reference

### 3.1 Dataset Macros

| Macro | Returns | Example (env=dev2) |
|-------|---------|-------------------|
| `get_env_datasets()` | All datasets dict | `{internal: 'dev2_internal', ...}` |
| `get_env_dataset('internal')` | Specific dataset | `'dev2_internal'` |
| `get_internal_dataset()` | INTERNAL dataset | `'dev2_internal'` |
| `get_interface_dataset()` | INTERFACE dataset | `'dev2_interface'` |
| `get_analysis_dataset()` | ANALYSIS dataset | `'dev2_analysis'` |
| `get_test_dataset()` | TEST dataset | `'dev2_test'` |
| `get_external_dataset()` | EXTERNAL dataset | `'dev2_external'` |

### 3.2 Environment Macros

| Macro | Returns | Example |
|-------|---------|---------|
| `var('env')` | Current environment | `'dev2'` |
| `get_env_project_id()` | BigQuery project | `'mycompany-dev-002'` |
| `get_env_prefix()` | Environment prefix | `'dev2'` |
| `get_env_gcs_bucket()` | GCS bucket | `'gs://mycompany-dev2-data'` |
| `is_production()` | Boolean | `false` |
| `is_uat()` | Boolean | `false` |
| `is_development()` | Boolean | `true` |

### 3.3 Reference Macros

| Macro | Purpose | Example |
|-------|---------|---------|
| `fq_ref(ds_type, schema, table)` | Full table ref | `` `proj.dev2_analysis_marts.table` `` |
| `fq_ref_env(env, ds_type, schema, table)` | Cross-env ref | `` `proj.prod_analysis_marts.table` `` |

### 3.4 Usage in Models

```sql
SELECT
    *,
    -- Environment metadata
    '{{ var("env") }}' AS _environment,
    '{{ get_env_project_id() }}' AS _project,

    -- Dataset metadata
    '{{ get_internal_dataset() }}' AS _internal_ds,
    '{{ get_analysis_dataset() }}' AS _analysis_ds,

    -- Current model's target
    '{{ config.get("dataset_type", "internal") }}' AS _dataset_type

FROM {{ source('domain', 'table') }}
```

---

## 4. Command Quick Reference

### 4.1 Run Commands

```bash
# Run all models (default env)
dbt run --target dev1 --vars '{env: dev1}'

# Run specific model
dbt run --target dev2 --vars '{env: dev2}' --select model_name

# Run models by dataset type (using tags)
dbt run --target dev2 --vars '{env: dev2}' --select tag:interface
dbt run --target dev2 --vars '{env: dev2}' --select tag:external

# Run by directory (all go to same dataset type)
dbt run --target dev2 --vars '{env: dev2}' --select path:models/marts/*
```

### 4.2 Debug Commands

```bash
# Log all environment and dataset info
dbt run-operation log_env_info --vars '{env: dev2}'

# Compile to check routing
dbt compile --target dev2 --vars '{env: dev2}' --select model_name

# View compiled SQL
cat target/compiled/multi_source_analytics/models/path/model.sql
```

### 4.3 Environment Commands

```bash
# DEV environments
dbt run --target dev1 --vars '{env: dev1}'
dbt run --target dev2 --vars '{env: dev2}'
dbt run --target dev3 --vars '{env: dev3}'

# UAT environments
dbt run --target uat1 --vars '{env: uat1}'
dbt run --target uat2 --vars '{env: uat2}'
dbt run --target uat3 --vars '{env: uat3}'

# CDEV environments
dbt run --target cdev1 --vars '{env: cdev1}'
dbt run --target cdev2 --vars '{env: cdev2}'
dbt run --target cdev3 --vars '{env: cdev3}'

# Production
dbt run --target prod --vars '{env: prod}'
```

---

## 5. File Location Reference

| What you need | File location |
|---------------|---------------|
| Environment + Dataset definitions | `dbt_project.yml` → `vars.environments` |
| Dataset type list | `dbt_project.yml` → `vars.dataset_types` |
| Model → Dataset routing | `dbt_project.yml` → `models.*.+dataset_type` |
| Connection profiles | `profiles.yml` |
| Dataset macros | `macros/env_utils.sql` |
| Source definitions | `models/staging/{domain}/_{domain}__sources.yml` |
| Interface models | `models/interface/` |
| External models | `models/external/` |

---

## 6. Configuration Structure

### 6.1 Environment with 5 Datasets

```yaml
# dbt_project.yml
vars:
  environments:
    {env_name}:
      project_id: 'bigquery-project-id'
      env_prefix: '{env_name}'
      gcs_bucket: 'gs://bucket-name'
      datasets:
        internal: '{env_name}_internal'
        interface: '{env_name}_interface'
        analysis: '{env_name}_analysis'
        test: '{env_name}_test'
        external: '{env_name}_external'
      source_project_overrides: {}
```

### 6.2 Model Config with Dataset Type

```sql
{{
    config(
        materialized='table',
        dataset_type='analysis',  -- internal|interface|analysis|test|external
        schema='marts'            -- Optional: appended to dataset name
    )
}}
```

---

## 7. Current Environments Summary

| Env | Project | Datasets |
|-----|---------|----------|
| dev1 | mycompany-dev-001 | dev1_internal, dev1_interface, dev1_analysis, dev1_test, dev1_external |
| dev2 | mycompany-dev-002 | dev2_internal, dev2_interface, dev2_analysis, dev2_test, dev2_external |
| dev3 | mycompany-dev-003 | dev3_internal, dev3_interface, dev3_analysis, dev3_test, dev3_external |
| uat1 | mycompany-uat-001 | uat1_internal, uat1_interface, uat1_analysis, uat1_test, uat1_external |
| uat2 | mycompany-uat-002 | uat2_internal, uat2_interface, uat2_analysis, uat2_test, uat2_external |
| uat3 | mycompany-uat-003 | uat3_internal, uat3_interface, uat3_analysis, uat3_test, uat3_external |
| cdev1 | mycompany-cdev-001 | cdev1_internal, cdev1_interface, cdev1_analysis, cdev1_test, cdev1_external |
| cdev2 | mycompany-cdev-002 | cdev2_internal, cdev2_interface, cdev2_analysis, cdev2_test, cdev2_external |
| cdev3 | mycompany-cdev-003 | cdev3_internal, cdev3_interface, cdev3_analysis, cdev3_test, cdev3_external |
| prod | mycompany-prod-001 | prod_internal, prod_interface, prod_analysis, prod_test, prod_external |

**Total: 10 environments × 5 datasets = 50 datasets**

---

## 8. Troubleshooting

| Problem | Quick Fix |
|---------|-----------|
| Model goes to wrong dataset | Check `dataset_type` in model config |
| Dataset not found | Verify dataset exists in environment config |
| Profile not found | `export DBT_PROFILES_DIR=$(pwd)` |
| Wrong environment | Check `--target` and `--vars '{env: ...}'` match |

### Debug Dataset Routing

```sql
-- Add to model temporarily
SELECT
    '{{ config.get("dataset_type", "internal") }}' AS configured_type,
    '{{ get_env_dataset(config.get("dataset_type", "internal")) }}' AS target_dataset
```

---

## 9. Documentation Links

| Topic | Document |
|-------|----------|
| Full architecture | [01-architecture-overview.md](01-architecture-overview.md) |
| Source management | [02-source-management.md](02-source-management.md) |
| Environment setup | [03-environment-configuration.md](03-environment-configuration.md) |
| Development guide | [04-development-guide.md](04-development-guide.md) |
| **Multi-dataset guide** | [06-multi-dataset-architecture.md](06-multi-dataset-architecture.md) |
