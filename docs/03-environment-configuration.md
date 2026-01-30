# Environment & Profile Configuration Guide

## Document Information

| Attribute | Value |
|-----------|-------|
| Document Type | Technical Guide |
| Version | 1.0 |
| Last Updated | 2024 |

---

## 1. Overview

This document describes how to configure and manage the **10+ logical environments** and their associated **BigQuery connection profiles** in the dbt project.

---

## 2. Environment Architecture

### 2.1 Environment Types

| Type | Environments | Purpose | Data Source |
|------|--------------|---------|-------------|
| **DEV** | dev1, dev2, dev3 | Developer sandboxes | Dev source projects |
| **CDEV** | cdev1, cdev2, cdev3 | Continuous development | Dev source projects |
| **UAT** | uat1, uat2, uat3 | User acceptance testing | UAT/Prod source projects |
| **PROD** | prod | Production | Prod source projects |

### 2.2 Environment Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                    ENVIRONMENT PROMOTION FLOW                        │
└─────────────────────────────────────────────────────────────────────┘

  DEV (dev1-3)          CDEV (cdev1-3)         UAT (uat1-3)          PROD
  ┌─────────┐           ┌─────────┐           ┌─────────┐         ┌─────────┐
  │Developer│    CI     │  CI/CD  │   Release │   QA    │  Deploy │Production│
  │ Testing │ ───────▶  │ Testing │ ────────▶ │ Testing │ ──────▶ │         │
  └─────────┘           └─────────┘           └─────────┘         └─────────┘
       │                     │                     │                    │
       ▼                     ▼                     ▼                    ▼
  Dev Sources           Dev Sources          UAT Sources         Prod Sources
```

---

## 3. Configuration Files

### 3.1 File Locations

| File | Location | Purpose |
|------|----------|---------|
| `dbt_project.yml` | Project root | Environment definitions, source mappings |
| `profiles.yml` | Project root or `~/.dbt/` | BigQuery connection details |
| `vars/env_*.yml` | `vars/` directory | Environment-specific variable overrides |

### 3.2 Configuration Hierarchy

```
┌─────────────────────────────────────────────────────────────────────┐
│                   CONFIGURATION HIERARCHY                            │
│                   (Higher overrides lower)                           │
└─────────────────────────────────────────────────────────────────────┘

  ┌─────────────────────────────────────────────────────────────────┐
  │  CLI Arguments (--vars, --target)                                │  ◄── Highest Priority
  └─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
  ┌─────────────────────────────────────────────────────────────────┐
  │  Environment Variables (DBT_*, env_var())                        │
  └─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
  ┌─────────────────────────────────────────────────────────────────┐
  │  vars/*.yml files                                                │
  └─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
  ┌─────────────────────────────────────────────────────────────────┐
  │  profiles.yml (target-specific)                                  │
  └─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
  ┌─────────────────────────────────────────────────────────────────┐
  │  dbt_project.yml (vars section)                                  │  ◄── Lowest Priority
  └─────────────────────────────────────────────────────────────────┘
```

---

## 4. Environment Definitions (dbt_project.yml)

### 4.1 Structure

```yaml
# dbt_project.yml

vars:
  # Current environment (default)
  env: 'dev1'

  # ============================================================
  # ENVIRONMENT DEFINITIONS
  # ============================================================
  environments:
    # Development Environments
    dev1:
      project_id: 'mycompany-dev-001'        # Target BigQuery project
      dataset_prefix: 'dev1'                  # Schema/dataset prefix
      gcs_bucket: 'gs://mycompany-dev1-data'  # GCS bucket for exports
      source_project_overrides: {}            # No overrides (use defaults)

    dev2:
      project_id: 'mycompany-dev-002'
      dataset_prefix: 'dev2'
      gcs_bucket: 'gs://mycompany-dev2-data'
      source_project_overrides: {}

    # UAT with source overrides
    uat1:
      project_id: 'mycompany-uat-001'
      dataset_prefix: 'uat1'
      gcs_bucket: 'gs://mycompany-uat1-data'
      source_project_overrides:
        finance_project: 'mycompany-finance-uat'   # Override for UAT
        crm_project: 'mycompany-crm-uat'

    # Production
    prod:
      project_id: 'mycompany-prod-001'
      dataset_prefix: 'prod'
      gcs_bucket: 'gs://mycompany-prod-data'
      source_project_overrides:
        finance_project: 'mycompany-finance-prod'
        crm_project: 'mycompany-crm-prod'
        operations_project: 'mycompany-ops-prod'
```

### 4.2 Environment Configuration Fields

| Field | Type | Description | Example |
|-------|------|-------------|---------|
| `project_id` | String | Target BigQuery project for model outputs | `mycompany-dev-001` |
| `dataset_prefix` | String | Prefix for generated datasets | `dev1` |
| `gcs_bucket` | String | GCS bucket path for this environment | `gs://mycompany-dev1-data` |
| `source_project_overrides` | Object | Override default source projects | `{finance_project: 'prod-project'}` |

---

## 5. Connection Profiles (profiles.yml)

### 5.1 Profile Structure

```yaml
# profiles.yml

multi_source_analytics:           # Profile name (matches dbt_project.yml)
  target: dev1                    # Default target

  outputs:
    # ============================================================
    # DEVELOPMENT ENVIRONMENTS
    # ============================================================
    dev1:
      type: bigquery
      method: oauth               # Authentication method
      project: mycompany-dev-001  # BigQuery project
      dataset: dev1_analytics     # Default dataset
      threads: 4                  # Parallel threads
      timeout_seconds: 300        # Query timeout
      location: US                # BigQuery location
      priority: interactive       # Query priority
      retries: 1                  # Retry count

    dev2:
      type: bigquery
      method: oauth
      project: mycompany-dev-002
      dataset: dev2_analytics
      threads: 4
      timeout_seconds: 300
      location: US
      priority: interactive
      retries: 1

    # ============================================================
    # UAT ENVIRONMENTS (Service Account Auth)
    # ============================================================
    uat1:
      type: bigquery
      method: service_account
      project: mycompany-uat-001
      dataset: uat1_analytics
      threads: 8
      timeout_seconds: 600
      location: US
      priority: interactive
      retries: 2
      keyfile: "{{ env_var('DBT_UAT_KEYFILE') }}"

    # ============================================================
    # PRODUCTION (Higher Resources)
    # ============================================================
    prod:
      type: bigquery
      method: service_account
      project: mycompany-prod-001
      dataset: prod_analytics
      threads: 16
      timeout_seconds: 900
      location: US
      priority: batch             # Batch priority for prod
      retries: 3
      keyfile: "{{ env_var('DBT_PROD_KEYFILE') }}"
```

### 5.2 Profile Configuration Fields

| Field | Description | Dev | UAT | Prod |
|-------|-------------|-----|-----|------|
| `type` | Adapter type | bigquery | bigquery | bigquery |
| `method` | Auth method | oauth | service_account | service_account |
| `project` | Target project | dev-001 | uat-001 | prod-001 |
| `dataset` | Default dataset | dev1_analytics | uat1_analytics | prod_analytics |
| `threads` | Parallelism | 4 | 8 | 16 |
| `timeout_seconds` | Query timeout | 300 | 600 | 900 |
| `priority` | Query priority | interactive | interactive | batch |
| `retries` | Retry count | 1 | 2 | 3 |
| `keyfile` | Service account key | N/A | env var | env var |

### 5.3 Authentication Methods

#### OAuth (Development)

```yaml
method: oauth
# Uses gcloud auth application-default login
```

#### Service Account (UAT/Prod)

```yaml
method: service_account
keyfile: "{{ env_var('DBT_UAT_KEYFILE') }}"
# Or absolute path:
keyfile: /path/to/service-account.json
```

#### Service Account JSON (CI/CD)

```yaml
method: service_account_json
keyfile_json: "{{ env_var('DBT_KEYFILE_JSON') }}"
# Service account JSON stored as environment variable
```

---

## 6. Adding a New Environment

### Step 1: Add Environment Definition

```yaml
# dbt_project.yml
vars:
  environments:
    # Existing environments...

    # NEW: Add your environment
    newenv1:
      project_id: 'mycompany-newenv-001'
      dataset_prefix: 'newenv1'
      gcs_bucket: 'gs://mycompany-newenv1-data'
      source_project_overrides:
        # Add any source project overrides needed
        finance_project: 'mycompany-finance-newenv'
```

### Step 2: Add Connection Profile

```yaml
# profiles.yml
multi_source_analytics:
  outputs:
    # Existing profiles...

    # NEW: Add your profile
    newenv1:
      type: bigquery
      method: service_account
      project: mycompany-newenv-001
      dataset: newenv1_analytics
      threads: 4
      timeout_seconds: 300
      location: US
      priority: interactive
      retries: 1
      keyfile: "{{ env_var('DBT_NEWENV_KEYFILE') }}"
```

### Step 3: Create Variables File (Optional)

```yaml
# vars/env_newenv.yml
env: newenv1

# Additional overrides
source_project_overrides:
  finance_project: mycompany-finance-newenv

# Feature flags
enable_debug_columns: true
```

### Step 4: Set Up Authentication

```bash
# For service account auth
export DBT_NEWENV_KEYFILE=/path/to/newenv-service-account.json

# Or for CI/CD, set in secrets management
```

### Step 5: Test the New Environment

```bash
# Verify connection
dbt debug --target newenv1

# Run a test model
dbt run --target newenv1 --vars '{env: newenv1}' --select stg_finance__gl_accounts
```

---

## 7. Running dbt for Different Environments

### 7.1 Basic Commands

```bash
# Run with default environment (dev1)
dbt run

# Run for specific target
dbt run --target uat1

# Run with environment variable
dbt run --target uat1 --vars '{env: uat1}'

# Run with vars file
dbt run --target prod --vars "$(cat vars/env_prod.yml)"
```

### 7.2 Common Operations

```bash
# Test connection
dbt debug --target dev1

# Run all models
dbt run --target dev1 --vars '{env: dev1}'

# Run specific model
dbt run --target dev1 --vars '{env: dev1}' --select int_customer_360

# Run with dependencies
dbt run --target dev1 --vars '{env: dev1}' --select +mart_executive_dashboard

# Test models
dbt test --target dev1 --vars '{env: dev1}'

# Generate docs
dbt docs generate --target dev1 --vars '{env: dev1}'

# Check source freshness
dbt source freshness --target prod --vars '{env: prod}'
```

### 7.3 Full Refresh

```bash
# Force full refresh of incremental models
dbt run --target prod --vars '{env: prod}' --full-refresh
```

---

## 8. Source Project Resolution

### 8.1 Resolution Logic

```
┌─────────────────────────────────────────────────────────────────────┐
│                SOURCE PROJECT RESOLUTION FLOW                        │
└─────────────────────────────────────────────────────────────────────┘

  1. Check: Is there an override for this source in current environment?
     │
     ├── YES ──▶ Use override value
     │           environments.{env}.source_project_overrides.{source_key}
     │
     └── NO ───▶ Use default value
                 source_projects.{source_key}
```

### 8.2 Example Resolution

```yaml
# Configuration:
vars:
  source_projects:
    finance_project: mycompany-finance-dev    # Default

  environments:
    dev1:
      source_project_overrides: {}            # No override

    prod:
      source_project_overrides:
        finance_project: mycompany-finance-prod  # Override
```

```sql
-- In a model:
{{ source('finance', 'gl_accounts') }}

-- Resolves to:
-- dev1: `mycompany-finance-dev.finance_raw.gl_accounts`
-- prod: `mycompany-finance-prod.finance_raw.gl_accounts`
```

### 8.3 Using Macros for Resolution

```sql
-- Get resolved source project
{{ get_source_project('finance_project') }}

-- Get environment config
{{ get_env_project_id() }}
{{ get_env_dataset_prefix() }}
{{ get_env_gcs_bucket() }}

-- Check environment type
{% if is_production() %}
    -- Production logic
{% elif is_uat() %}
    -- UAT logic
{% else %}
    -- Dev logic
{% endif %}
```

---

## 9. Schema Generation

### 9.1 Custom Schema Macro

The project uses a custom `generate_schema_name` macro to create environment-prefixed schemas:

```sql
-- macros/env_utils.sql
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.dataset -%}
    {%- set env_prefix = var('environments')[var('env')]['dataset_prefix'] -%}

    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ env_prefix }}_{{ custom_schema_name }}
    {%- endif -%}
{%- endmacro %}
```

### 9.2 Schema Resolution Examples

| Model Config | dev1 | prod |
|--------------|------|------|
| `schema: staging` | `dev1_staging` | `prod_staging` |
| `schema: marts` | `dev1_marts` | `prod_marts` |
| No custom schema | `dev1_analytics` | `prod_analytics` |

---

## 10. Environment Variables

### 10.1 Required Environment Variables

| Variable | Purpose | Required For |
|----------|---------|--------------|
| `DBT_DEV_KEYFILE` | Dev service account | Dev (if SA auth) |
| `DBT_UAT_KEYFILE` | UAT service account | UAT |
| `DBT_CDEV_KEYFILE` | CDEV service account | CDEV |
| `DBT_PROD_KEYFILE` | Prod service account | Prod |

### 10.2 Setting Environment Variables

```bash
# Linux/Mac
export DBT_PROD_KEYFILE=/path/to/prod-service-account.json

# Windows
set DBT_PROD_KEYFILE=C:\path\to\prod-service-account.json

# CI/CD (GitHub Actions)
env:
  DBT_PROD_KEYFILE: ${{ secrets.DBT_PROD_KEYFILE }}
```

### 10.3 Using env_var() in Profiles

```yaml
# profiles.yml
prod:
  keyfile: "{{ env_var('DBT_PROD_KEYFILE') }}"

  # With default value
  threads: "{{ env_var('DBT_THREADS', '8') | int }}"
```

---

## 11. CI/CD Integration

### 11.1 GitHub Actions Example

```yaml
# .github/workflows/dbt.yml
name: dbt CI/CD

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  dbt-run:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3

      - name: Set up Python
        uses: actions/setup-python@v4
        with:
          python-version: '3.10'

      - name: Install dependencies
        run: pip install dbt-bigquery

      - name: Set up credentials
        env:
          DBT_KEYFILE_JSON: ${{ secrets.DBT_UAT_KEYFILE_JSON }}
        run: |
          echo "$DBT_KEYFILE_JSON" > /tmp/keyfile.json
          echo "DBT_UAT_KEYFILE=/tmp/keyfile.json" >> $GITHUB_ENV

      - name: dbt deps
        run: dbt deps

      - name: dbt run (UAT)
        run: dbt run --target uat1 --vars '{env: uat1}'

      - name: dbt test
        run: dbt test --target uat1 --vars '{env: uat1}'
```

### 11.2 Environment-Specific Workflows

```yaml
# Deploy to Production
- name: dbt run (Production)
  if: github.ref == 'refs/heads/main'
  env:
    DBT_PROD_KEYFILE: ${{ secrets.DBT_PROD_KEYFILE }}
  run: |
    dbt run --target prod --vars '{env: prod}'
    dbt test --target prod --vars '{env: prod}'
```

---

## 12. Troubleshooting

### 12.1 Connection Issues

```bash
# Test connection
dbt debug --target dev1

# Check credentials
gcloud auth application-default print-access-token

# Verify project access
bq ls --project_id=mycompany-dev-001
```

### 12.2 Environment Resolution Issues

```bash
# Log environment info
dbt run-operation log_env_info --vars '{env: dev1}'
```

```sql
-- Debug in model
SELECT
    '{{ var("env") }}' AS current_env,
    '{{ get_env_project_id() }}' AS target_project,
    '{{ get_source_project("finance_project") }}' AS finance_project
```

### 12.3 Common Errors

| Error | Cause | Solution |
|-------|-------|----------|
| `Profile not found` | profiles.yml not found | Set `DBT_PROFILES_DIR` or place in `~/.dbt/` |
| `Target not found` | Target name mismatch | Verify target name in profiles.yml |
| `Permission denied` | Missing BigQuery access | Check service account permissions |
| `Dataset not found` | Wrong project/dataset | Verify environment configuration |

---

## 13. Related Documentation

| Document | Description |
|----------|-------------|
| [01-architecture-overview.md](01-architecture-overview.md) | System architecture |
| [02-source-management.md](02-source-management.md) | Source configuration |
| [04-development-guide.md](04-development-guide.md) | Development workflows |
