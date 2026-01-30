# Multi-Source Analytics dbt Project

A dbt project designed to handle **50+ BigQuery source tables** across multiple projects/datasets with **10+ logical environments** (DEV, UAT, CDEV, PROD), each containing **5 separate datasets** for data segregation.

## Key Features

- **50+ source tables** organized across 6 domains (Finance, CRM, Marketing, Operations, Data Lake, External)
- **10 environments**: dev1-3, uat1-3, cdev1-3, prod
- **5 datasets per environment**: INTERNAL, INTERFACE, ANALYSIS, TEST, EXTERNAL
- **50 total datasets** (10 environments × 5 dataset types)
- **Dynamic routing** of models to appropriate datasets
- **Environment-specific source project overrides**

## Multi-Dataset Architecture

Each environment contains 5 datasets for data segregation:

```
┌─────────────────────────────────────────────────────────────────┐
│  ENVIRONMENT: dev2                                              │
├─────────────────────────────────────────────────────────────────┤
│  dev2_INTERNAL   → Staging, Intermediate models                 │
│  dev2_INTERFACE  → Data products, Event streams                 │
│  dev2_ANALYSIS   → Marts, Reporting models                      │
│  dev2_TEST       → Testing, Seeds                               │
│  dev2_EXTERNAL   → API exports, External BI feeds               │
└─────────────────────────────────────────────────────────────────┘
```

### Dataset Routing

| Model Directory | Dataset Type | Example (dev2) |
|-----------------|--------------|----------------|
| `models/staging/` | internal | dev2_internal_staging |
| `models/intermediate/` | internal | dev2_internal_intermediate |
| `models/marts/` | analysis | dev2_analysis_marts |
| `models/reporting/` | analysis | dev2_analysis_reporting |
| `models/interface/` | interface | dev2_interface_products |
| `models/external/` | external | dev2_external_exports |

## Project Structure

```
dbt-config-management/
├── dbt_project.yml          # Config with environments & 5 datasets each
├── profiles.yml             # BigQuery connection profiles
├── vars/                    # Environment-specific variable files
│   ├── env_dev.yml
│   ├── env_uat.yml
│   └── env_prod.yml
├── macros/
│   ├── env_utils.sql        # Environment & dataset macros
│   └── source_utils.sql     # Source resolution macros
├── models/
│   ├── staging/             # → INTERNAL dataset
│   │   ├── finance/
│   │   ├── crm/
│   │   ├── marketing/
│   │   ├── operations/
│   │   ├── datalake/
│   │   └── external/
│   ├── intermediate/        # → INTERNAL dataset
│   ├── marts/               # → ANALYSIS dataset
│   ├── reporting/           # → ANALYSIS dataset
│   ├── interface/           # → INTERFACE dataset (data products)
│   └── external/            # → EXTERNAL dataset (API exports)
├── docs/                    # Technical documentation
│   ├── 01-architecture-overview.md
│   ├── 02-source-management.md
│   ├── 03-environment-configuration.md
│   ├── 04-development-guide.md
│   ├── 05-quick-reference.md
│   └── 06-multi-dataset-architecture.md
└── tests/
```

## Quick Start

### Running for Different Environments

```bash
# Development
dbt run --target dev2 --vars '{env: dev2}'

# UAT
dbt run --target uat1 --vars '{env: uat1}'

# Production
dbt run --target prod --vars '{env: prod}'
```

### Debug Environment Configuration

```bash
dbt run-operation log_env_info --vars '{env: dev2}'
```

Output shows all 5 datasets:
```
╔══════════════════════════════════════════════════════════════╗
║               ENVIRONMENT CONFIGURATION                       ║
╠══════════════════════════════════════════════════════════════╣
║ Environment:    dev2                                          ║
║ Project ID:     mycompany-dev-002                            ║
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

## Creating Models for Specific Datasets

### Route to INTERFACE Dataset (Data Products)

```sql
{{
    config(
        materialized='table',
        dataset_type='interface'
    )
}}
SELECT * FROM {{ ref('int_customer_360') }}
```

### Route to EXTERNAL Dataset (API Exports)

```sql
{{
    config(
        materialized='table',
        dataset_type='external'
    )
}}
SELECT * FROM {{ ref('int_customer_data_product') }}
```

## Key Macros

### Dataset Macros

```sql
{{ get_internal_dataset() }}   -- Returns: 'dev2_internal'
{{ get_interface_dataset() }}  -- Returns: 'dev2_interface'
{{ get_analysis_dataset() }}   -- Returns: 'dev2_analysis'
{{ get_test_dataset() }}       -- Returns: 'dev2_test'
{{ get_external_dataset() }}   -- Returns: 'dev2_external'
```

### Environment Macros

```sql
{{ get_env_project_id() }}     -- Returns: 'mycompany-dev-002'
{{ get_env_prefix() }}         -- Returns: 'dev2'
{{ get_env_gcs_bucket() }}     -- Returns: 'gs://mycompany-dev2-data'
{{ is_production() }}          -- Returns: true/false
```

## Environment Inventory

| Env | Project | 5 Datasets |
|-----|---------|------------|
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

## Documentation

See the `docs/` directory for detailed documentation:

- [Architecture Overview](docs/01-architecture-overview.md)
- [Source Management](docs/02-source-management.md)
- [Environment Configuration](docs/03-environment-configuration.md)
- [Development Guide](docs/04-development-guide.md)
- [Quick Reference](docs/05-quick-reference.md)
- [Multi-Dataset Architecture](docs/06-multi-dataset-architecture.md)

## Adding a New Environment

1. Add to `dbt_project.yml`:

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

2. Add to `profiles.yml`:

```yaml
newenv1:
  type: bigquery
  project: mycompany-newenv-001
  dataset: newenv1_internal
  threads: 4
  keyfile: "{{ env_var('DBT_NEWENV_KEYFILE') }}"
```

3. Run: `dbt run --target newenv1 --vars '{env: newenv1}'`
