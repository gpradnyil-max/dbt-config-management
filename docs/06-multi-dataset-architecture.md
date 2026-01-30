# Multi-Dataset Architecture Guide

## Document Information

| Attribute | Value |
|-----------|-------|
| Document Type | Technical Architecture |
| Version | 1.0 |
| Last Updated | 2024 |

---

## 1. Overview

Each environment in this dbt project contains **5 separate BigQuery datasets**, each serving a specific purpose in the data architecture. This design provides clear data segregation, access control, and organized data product delivery.

---

## 2. Dataset Types

### 2.1 Dataset Structure Per Environment

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                     ENVIRONMENT: DEV2 (Example)                             │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │  dev2_INTERNAL                                                      │   │
│   │  ─────────────────                                                  │   │
│   │  • Staging models (stg_*)                                           │   │
│   │  • Intermediate models (int_*)                                      │   │
│   │  • Snapshots                                                        │   │
│   │  • Internal transformations                                         │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │  dev2_INTERFACE                                                     │   │
│   │  ─────────────────                                                  │   │
│   │  • Data products                                                    │   │
│   │  • Event streams                                                    │   │
│   │  • Versioned contracts                                              │   │
│   │  • Cross-team shared data                                           │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │  dev2_ANALYSIS                                                      │   │
│   │  ─────────────────                                                  │   │
│   │  • Business marts (mart_*)                                          │   │
│   │  • Reporting models (rpt_*)                                         │   │
│   │  • KPI dashboards                                                   │   │
│   │  • Analytics outputs                                                │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │  dev2_TEST                                                          │   │
│   │  ─────────────────                                                  │   │
│   │  • Test schemas                                                     │   │
│   │  • Seed data                                                        │   │
│   │  • Data quality outputs                                             │   │
│   │  • Validation results                                               │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │  dev2_EXTERNAL                                                      │   │
│   │  ─────────────────                                                  │   │
│   │  • API exports (ext_*)                                              │   │
│   │  • External BI tool feeds                                           │   │
│   │  • Partner data exports                                             │   │
│   │  • Public data products                                             │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 2.2 Dataset Purpose Matrix

| Dataset Type | Purpose | Model Prefix | Access Level |
|--------------|---------|--------------|--------------|
| **INTERNAL** | Raw transformations, staging, intermediate | `stg_*`, `int_*` | Data Team Only |
| **INTERFACE** | Data products, contracts, shared data | `int_*_product`, streams | Cross-Team |
| **ANALYSIS** | Business marts, reporting, dashboards | `mart_*`, `rpt_*` | Business Users |
| **TEST** | Testing, seeds, quality outputs | seeds, test results | Data Team Only |
| **EXTERNAL** | API exports, external consumers | `ext_*` | External/Partners |

---

## 3. Complete Dataset Inventory

### 3.1 All Environments

| Environment | INTERNAL | INTERFACE | ANALYSIS | TEST | EXTERNAL |
|-------------|----------|-----------|----------|------|----------|
| dev1 | dev1_internal | dev1_interface | dev1_analysis | dev1_test | dev1_external |
| dev2 | dev2_internal | dev2_interface | dev2_analysis | dev2_test | dev2_external |
| dev3 | dev3_internal | dev3_interface | dev3_analysis | dev3_test | dev3_external |
| uat1 | uat1_internal | uat1_interface | uat1_analysis | uat1_test | uat1_external |
| uat2 | uat2_internal | uat2_interface | uat2_analysis | uat2_test | uat2_external |
| uat3 | uat3_internal | uat3_interface | uat3_analysis | uat3_test | uat3_external |
| cdev1 | cdev1_internal | cdev1_interface | cdev1_analysis | cdev1_test | cdev1_external |
| cdev2 | cdev2_internal | cdev2_interface | cdev2_analysis | cdev2_test | cdev2_external |
| cdev3 | cdev3_internal | cdev3_interface | cdev3_analysis | cdev3_test | cdev3_external |
| prod | prod_internal | prod_interface | prod_analysis | prod_test | prod_external |

**Total: 50 datasets** (10 environments × 5 dataset types)

---

## 4. Model to Dataset Routing

### 4.1 Automatic Routing via dbt_project.yml

Models are automatically routed to the correct dataset based on their directory:

```yaml
# dbt_project.yml
models:
  multi_source_analytics:
    staging:
      +dataset_type: internal     # → {env}_internal

    intermediate:
      +dataset_type: internal     # → {env}_internal

    marts:
      +dataset_type: analysis     # → {env}_analysis

    reporting:
      +dataset_type: analysis     # → {env}_analysis

    interface:
      +dataset_type: interface    # → {env}_interface

    external:
      +dataset_type: external     # → {env}_external
```

### 4.2 Manual Override in Model Config

You can override the dataset type in individual models:

```sql
{{
    config(
        materialized='table',
        dataset_type='interface'  -- Override: route to INTERFACE dataset
    )
}}
```

### 4.3 Routing Flow

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                      MODEL → DATASET ROUTING FLOW                           │
└─────────────────────────────────────────────────────────────────────────────┘

  Model Definition
        │
        ▼
  ┌─────────────────────────────────────────────────────────────────────────┐
  │  1. Check model config for `dataset_type`                               │
  │     - If set → use specified dataset_type                               │
  │     - If not set → check directory-level config                         │
  └─────────────────────────────────────────────────────────────────────────┘
        │
        ▼
  ┌─────────────────────────────────────────────────────────────────────────┐
  │  2. Get base dataset from environment config                            │
  │     environments.{env}.datasets.{dataset_type}                          │
  │     Example: environments.dev2.datasets.internal → "dev2_internal"      │
  └─────────────────────────────────────────────────────────────────────────┘
        │
        ▼
  ┌─────────────────────────────────────────────────────────────────────────┐
  │  3. Append custom schema suffix (if specified)                          │
  │     Base: "dev2_internal" + Schema: "staging" → "dev2_internal_staging" │
  └─────────────────────────────────────────────────────────────────────────┘
        │
        ▼
  Final Dataset: `mycompany-dev-002.dev2_internal_staging.model_name`
```

---

## 5. Configuration Reference

### 5.1 Environment Definition Structure

```yaml
# dbt_project.yml
vars:
  environments:
    dev2:                                    # Environment name
      project_id: 'mycompany-dev-002'        # BigQuery project
      env_prefix: 'dev2'                     # Prefix for naming
      gcs_bucket: 'gs://mycompany-dev2-data' # GCS bucket

      datasets:                              # 5 DATASETS
        internal: 'dev2_internal'            # Staging, intermediate
        interface: 'dev2_interface'          # Data products
        analysis: 'dev2_analysis'            # Marts, reporting
        test: 'dev2_test'                    # Testing, seeds
        external: 'dev2_external'            # API, exports

      source_project_overrides: {}           # Source overrides
```

### 5.2 Adding a New Environment

When adding a new environment, you must define all 5 datasets:

```yaml
# Add to dbt_project.yml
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

---

## 6. Macro Reference

### 6.1 Dataset Getter Macros

```sql
-- Get all datasets for current environment
{{ get_env_datasets() }}
-- Returns: {'internal': 'dev2_internal', 'interface': 'dev2_interface', ...}

-- Get specific dataset by type
{{ get_env_dataset('internal') }}    -- Returns: 'dev2_internal'
{{ get_env_dataset('interface') }}   -- Returns: 'dev2_interface'
{{ get_env_dataset('analysis') }}    -- Returns: 'dev2_analysis'
{{ get_env_dataset('test') }}        -- Returns: 'dev2_test'
{{ get_env_dataset('external') }}    -- Returns: 'dev2_external'

-- Shorthand macros
{{ get_internal_dataset() }}    -- Returns: 'dev2_internal'
{{ get_interface_dataset() }}   -- Returns: 'dev2_interface'
{{ get_analysis_dataset() }}    -- Returns: 'dev2_analysis'
{{ get_test_dataset() }}        -- Returns: 'dev2_test'
{{ get_external_dataset() }}    -- Returns: 'dev2_external'
```

### 6.2 Fully Qualified References

```sql
-- Reference table in specific dataset type
{{ fq_ref('analysis', 'marts', 'customer_summary') }}
-- Returns: `mycompany-dev-002.dev2_analysis_marts.customer_summary`

-- Reference table in another environment
{{ fq_ref_env('prod', 'analysis', 'marts', 'customer_summary') }}
-- Returns: `mycompany-prod-001.prod_analysis_marts.customer_summary`
```

### 6.3 Schema Generation

The `generate_schema_name` macro automatically routes models:

```sql
-- Input: model with dataset_type='analysis', schema='marts'
-- Environment: dev2
-- Output dataset: dev2_analysis_marts
```

---

## 7. Usage Examples

### 7.1 Creating a Model for INTERFACE Dataset

```sql
-- models/interface/my_data_product.sql
{{
    config(
        materialized='table',
        dataset_type='interface',    -- Route to INTERFACE dataset
        tags=['data-product']
    )
}}

SELECT
    *,
    '{{ get_interface_dataset() }}' AS _target_dataset
FROM {{ ref('int_customer_360') }}
```

### 7.2 Creating a Model for EXTERNAL Dataset

```sql
-- models/external/my_api_export.sql
{{
    config(
        materialized='table',
        dataset_type='external',     -- Route to EXTERNAL dataset
        tags=['api', 'export']
    )
}}

SELECT
    id,
    name,
    '{{ get_external_dataset() }}' AS _target_dataset
FROM {{ ref('int_customer_data_product') }}
```

### 7.3 Querying Across Datasets

```sql
-- Reference model in ANALYSIS dataset from EXTERNAL model
SELECT *
FROM {{ fq_ref('analysis', 'marts', 'revenue_summary') }}
```

---

## 8. Access Control Recommendations

### 8.1 BigQuery IAM by Dataset Type

| Dataset Type | Recommended IAM | Groups |
|--------------|-----------------|--------|
| INTERNAL | `roles/bigquery.dataViewer` | data-team@company.com |
| INTERFACE | `roles/bigquery.dataViewer` | data-consumers@company.com |
| ANALYSIS | `roles/bigquery.dataViewer` | business-users@company.com |
| TEST | `roles/bigquery.dataViewer` | data-team@company.com |
| EXTERNAL | `roles/bigquery.dataViewer` | external-partners@company.com |

### 8.2 Data Classification

| Dataset Type | Data Sensitivity | PII Handling |
|--------------|-----------------|--------------|
| INTERNAL | High | Raw PII allowed |
| INTERFACE | Medium | PII masked/tokenized |
| ANALYSIS | Medium | PII aggregated |
| TEST | Low | Synthetic data only |
| EXTERNAL | Low | No PII |

---

## 9. Debugging

### 9.1 Log Environment and Dataset Info

```bash
dbt run-operation log_env_info --vars '{env: dev2}'
```

Output:
```
╔══════════════════════════════════════════════════════════════╗
║               ENVIRONMENT CONFIGURATION                       ║
╠══════════════════════════════════════════════════════════════╣
║ Environment:    dev2                                          ║
║ Project ID:     mycompany-dev-002                            ║
║ Env Prefix:     dev2                                         ║
║ GCS Bucket:     gs://mycompany-dev2-data                     ║
╠══════════════════════════════════════════════════════════════╣
║                    DATASETS                                   ║
╠══════════════════════════════════════════════════════════════╣
║ INTERNAL:       dev2_internal                                ║
║ INTERFACE:      dev2_interface                               ║
║ ANALYSIS:       dev2_analysis                                ║
║ TEST:           dev2_test                                    ║
║ EXTERNAL:       dev2_external                                ║
╚══════════════════════════════════════════════════════════════╝
```

### 9.2 Check Model Routing

Add to model for debugging:
```sql
SELECT
    '{{ var("env") }}' AS environment,
    '{{ config.get("dataset_type", "internal") }}' AS dataset_type,
    '{{ get_env_dataset(config.get("dataset_type", "internal")) }}' AS target_dataset
```

---

## 10. Related Documentation

| Document | Description |
|----------|-------------|
| [01-architecture-overview.md](01-architecture-overview.md) | System architecture |
| [02-source-management.md](02-source-management.md) | Source configuration |
| [03-environment-configuration.md](03-environment-configuration.md) | Environment setup |
| [04-development-guide.md](04-development-guide.md) | Development workflows |
| [05-quick-reference.md](05-quick-reference.md) | Cheat sheet |
