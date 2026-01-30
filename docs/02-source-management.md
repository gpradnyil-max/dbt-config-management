# Source Management Guide

## Document Information

| Attribute | Value |
|-----------|-------|
| Document Type | Technical Guide |
| Version | 1.0 |
| Last Updated | 2024 |

---

## 1. Overview

This document describes how to manage **source definitions** in the multi-source dbt project. Sources represent the raw tables in BigQuery that feed into the transformation pipeline.

---

## 2. Source Organization

### 2.1 Directory Structure

Sources are organized by **domain** under the `models/staging/` directory:

```
models/staging/
├── finance/
│   ├── _finance__sources.yml      # Source definitions
│   ├── _finance__models.yml       # Model documentation
│   └── stg_finance__*.sql         # Staging models
├── crm/
│   ├── _crm__sources.yml
│   ├── _crm__models.yml
│   └── stg_crm__*.sql
├── marketing/
│   ├── _marketing__sources.yml
│   └── ...
├── operations/
│   ├── _operations__sources.yml
│   └── ...
├── datalake/
│   ├── _datalake__sources.yml
│   └── ...
└── external/
    └── (defined in _datalake__sources.yml)
```

### 2.2 Naming Conventions

| Item | Convention | Example |
|------|------------|---------|
| Source YAML | `_{domain}__sources.yml` | `_finance__sources.yml` |
| Model YAML | `_{domain}__models.yml` | `_finance__models.yml` |
| Staging Model | `stg_{domain}__{table}.sql` | `stg_finance__gl_accounts.sql` |
| Source Name | Domain name (lowercase) | `finance`, `crm` |

---

## 3. Source Configuration Structure

### 3.1 Basic Source Definition

```yaml
# models/staging/{domain}/_{domain}__sources.yml
version: 2

sources:
  - name: finance                                    # Source name (used in source() macro)
    description: "Finance system data"

    # Dynamic project/dataset resolution
    database: "{{ var('source_projects')['finance_project'] }}"
    schema: "{{ var('source_projects')['finance_dataset'] }}"

    # Freshness monitoring (optional)
    freshness:
      warn_after: {count: 12, period: hour}
      error_after: {count: 24, period: hour}
    loaded_at_field: _loaded_at                      # Column for freshness check

    tables:
      - name: gl_accounts
        description: "General ledger chart of accounts"
        columns:
          - name: account_id
            description: "Primary key"
            tests:
              - unique
              - not_null
```

### 3.2 Key Configuration Elements

| Element | Purpose | Required |
|---------|---------|----------|
| `name` | Source identifier for `source()` macro | Yes |
| `database` | BigQuery project ID (use Jinja for dynamic resolution) | Yes |
| `schema` | BigQuery dataset name | Yes |
| `freshness` | Data freshness monitoring thresholds | No |
| `loaded_at_field` | Timestamp column for freshness checks | No |
| `tables` | List of table definitions | Yes |

---

## 4. Adding a New Source Domain

### Step 1: Define Source Project Mapping

Add the new source project to `dbt_project.yml`:

```yaml
# dbt_project.yml
vars:
  source_projects:
    # Existing sources...

    # NEW: Add your domain
    newdomain_project: mycompany-newdomain-dev     # Project ID
    newdomain_dataset: newdomain_raw               # Dataset name
```

### Step 2: Create Source Directory

```bash
mkdir -p models/staging/newdomain
```

### Step 3: Create Source YAML

```yaml
# models/staging/newdomain/_newdomain__sources.yml
version: 2

sources:
  - name: newdomain
    description: "Description of this data domain"
    database: "{{ var('source_projects')['newdomain_project'] }}"
    schema: "{{ var('source_projects')['newdomain_dataset'] }}"

    freshness:
      warn_after: {count: 12, period: hour}
      error_after: {count: 24, period: hour}
    loaded_at_field: _loaded_at

    tables:
      - name: table_one
        description: "First table in this domain"
        columns:
          - name: id
            tests:
              - unique
              - not_null

      - name: table_two
        description: "Second table in this domain"
```

### Step 4: Add Environment Overrides (if needed)

If this source needs different projects in different environments:

```yaml
# dbt_project.yml
vars:
  environments:
    dev1:
      source_project_overrides: {}    # Uses default

    uat1:
      source_project_overrides:
        newdomain_project: mycompany-newdomain-uat    # UAT override

    prod:
      source_project_overrides:
        newdomain_project: mycompany-newdomain-prod   # Prod override
```

### Step 5: Create Staging Models

```sql
-- models/staging/newdomain/stg_newdomain__table_one.sql
{{
    config(
        materialized='view',
        tags=['newdomain']
    )
}}

WITH source AS (
    SELECT * FROM {{ source('newdomain', 'table_one') }}
),

renamed AS (
    SELECT
        id,
        -- Add column transformations
        column_a,
        column_b,

        -- Environment metadata
        '{{ var("env") }}' AS _dbt_environment
    FROM source
)

SELECT * FROM renamed
```

---

## 5. Adding Tables to Existing Sources

### Step 1: Add Table to Source YAML

```yaml
# models/staging/finance/_finance__sources.yml
sources:
  - name: finance
    tables:
      # Existing tables...

      # NEW: Add your table
      - name: new_table_name
        description: "Description of the new table"
        columns:
          - name: primary_key_column
            tests:
              - unique
              - not_null
          - name: foreign_key_column
            tests:
              - relationships:
                  to: ref('stg_finance__other_table')
                  field: id
```

### Step 2: Create Staging Model

```sql
-- models/staging/finance/stg_finance__new_table_name.sql
{{
    config(
        materialized='view',
        tags=['finance', 'new_feature']
    )
}}

WITH source AS (
    SELECT * FROM {{ source('finance', 'new_table_name') }}
),

renamed AS (
    SELECT
        -- Transformations
        *
    FROM source
)

SELECT * FROM renamed
```

### Step 3: Document the Model

```yaml
# models/staging/finance/_finance__models.yml
models:
  # Existing models...

  - name: stg_finance__new_table_name
    description: "Staged new table data"
    columns:
      - name: primary_key_column
        description: "Primary key"
        tests:
          - unique
          - not_null
```

---

## 6. Current Source Inventory

### 6.1 Finance Domain (20 tables)

| Table | Description | Freshness |
|-------|-------------|-----------|
| `gl_accounts` | Chart of accounts | 24h |
| `gl_journal_entries` | Journal entry headers | 24h |
| `gl_journal_lines` | Journal entry lines | 24h |
| `gl_periods` | Fiscal periods | 24h |
| `gl_balances` | Account balances | 24h |
| `ap_vendors` | Vendor master | 24h |
| `ap_invoices` | AP invoices | 24h |
| `ap_invoice_lines` | AP invoice lines | 24h |
| `ap_payments` | AP payments | 24h |
| `ap_payment_terms` | Payment terms | 24h |
| `ar_customers` | AR customers | 24h |
| `ar_invoices` | AR invoices | 24h |
| `ar_invoice_lines` | AR invoice lines | 24h |
| `ar_receipts` | AR receipts | 24h |
| `ar_aging` | AR aging | 24h |
| `fa_assets` | Fixed assets | 24h |
| `fa_depreciation` | Depreciation | 24h |
| `fa_transactions` | Asset transactions | 24h |
| `budget_headers` | Budget headers | 24h |
| `budget_lines` | Budget lines | 24h |
| `budget_versions` | Budget versions | 24h |

### 6.2 CRM Domain (20 tables)

| Table | Description | Freshness |
|-------|-------------|-----------|
| `accounts` | Salesforce accounts | 12h |
| `contacts` | Salesforce contacts | 12h |
| `leads` | Sales leads | 12h |
| `opportunities` | Sales opportunities | 12h |
| `opportunity_line_items` | Opportunity products | 12h |
| `opportunity_stages` | Stage history | 12h |
| `tasks` | Activities - tasks | 12h |
| `events` | Activities - events | 12h |
| `activity_history` | Activity history | 12h |
| `products` | Product catalog | 12h |
| `pricebook_entries` | Price book | 12h |
| `quotes` | Sales quotes | 12h |
| `quote_line_items` | Quote lines | 12h |
| `cases` | Support cases | 12h |
| `case_comments` | Case comments | 12h |
| `users` | Salesforce users | 12h |
| `user_roles` | User roles | 12h |
| `teams` | Account teams | 12h |
| `custom_subscriptions__c` | Custom: Subscriptions | 12h |
| `custom_usage_metrics__c` | Custom: Usage | 12h |

### 6.3 Marketing Domain (18 tables)

| Table | Description | Freshness |
|-------|-------------|-----------|
| `campaigns` | Campaign master | 48h |
| `campaign_members` | Campaign responses | 48h |
| `campaign_costs` | Campaign spend | 48h |
| `email_sends` | Email sends | 48h |
| `email_opens` | Email opens | 48h |
| `email_clicks` | Email clicks | 48h |
| `email_bounces` | Email bounces | 48h |
| `email_unsubscribes` | Unsubscribes | 48h |
| `ad_accounts` | Ad accounts | 48h |
| `ad_campaigns` | Ad campaigns | 48h |
| `ad_groups` | Ad groups | 48h |
| `ad_creatives` | Ad creatives | 48h |
| `ad_performance_daily` | Daily ad metrics | 48h |
| `ga4_events` | GA4 events | 48h |
| `ga4_sessions` | GA4 sessions | 48h |
| `ga4_conversions` | GA4 conversions | 48h |
| `attribution_touchpoints` | Touchpoints | 48h |
| `attribution_paths` | Journey paths | 48h |

### 6.4 Operations Domain (18 tables)

| Table | Description | Freshness |
|-------|-------------|-----------|
| `orders` | Customer orders | 4h |
| `order_lines` | Order line items | 4h |
| `order_status_history` | Status changes | 4h |
| `products` | Product master | 4h |
| `inventory_levels` | Current inventory | 4h |
| `inventory_transactions` | Inventory movements | 4h |
| `warehouses` | Warehouse master | 4h |
| `shipments` | Shipments | 4h |
| `shipment_lines` | Shipment lines | 4h |
| `carriers` | Shipping carriers | 4h |
| `tracking_events` | Tracking events | 4h |
| `returns` | Return authorizations | 4h |
| `return_lines` | Return lines | 4h |
| `refunds` | Refunds | 4h |
| `suppliers` | Supplier master | 4h |
| `purchase_orders` | Purchase orders | 4h |
| `po_lines` | PO line items | 4h |
| `supplier_performance` | Supplier metrics | 4h |

### 6.5 Data Lake Domain (11 tables)

| Table | Description | Freshness |
|-------|-------------|-----------|
| `clickstream_events` | Raw clickstream | 6h |
| `page_views` | Page views | 6h |
| `user_sessions` | Sessions | 6h |
| `app_events` | App events | 6h |
| `error_logs` | Error logs | 6h |
| `api_requests` | API requests | 6h |
| `device_telemetry` | IoT telemetry | 6h |
| `sensor_readings` | Sensor data | 6h |
| `cdc_customers` | CDC: Customers | 6h |
| `cdc_orders` | CDC: Orders | 6h |
| `cdc_products` | CDC: Products | 6h |

### 6.6 External Domain (10 tables)

| Table | Description | Freshness |
|-------|-------------|-----------|
| `exchange_rates` | Currency rates | N/A |
| `market_indices` | Market indices | N/A |
| `commodity_prices` | Commodity prices | N/A |
| `postal_codes` | Postal codes | N/A |
| `geo_regions` | Geographic regions | N/A |
| `timezone_mapping` | Timezones | N/A |
| `industry_benchmarks` | Industry benchmarks | N/A |
| `competitor_data` | Competitor intel | N/A |
| `company_firmographics` | Firmographics | N/A |
| `contact_enrichment` | Contact enrichment | N/A |

---

## 7. Source Freshness Monitoring

### 7.1 Running Freshness Checks

```bash
# Check all sources
dbt source freshness

# Check specific source
dbt source freshness --select source:finance

# Check with specific environment
dbt source freshness --target uat1 --vars '{env: uat1}'
```

### 7.2 Freshness Configuration

```yaml
# In source YAML
freshness:
  warn_after: {count: 12, period: hour}   # Warning threshold
  error_after: {count: 24, period: hour}  # Error threshold
loaded_at_field: _loaded_at                # Timestamp column
```

### 7.3 Freshness Results

Results are saved to `target/sources.json` and can be integrated with alerting systems.

---

## 8. Cross-Project Source References

### 8.1 Using the source() Macro

```sql
-- Standard usage (resolves project/dataset from config)
SELECT * FROM {{ source('finance', 'gl_accounts') }}
```

### 8.2 Using cross_project_ref() Macro

For tables not defined as sources:

```sql
-- Dynamic cross-project reference
SELECT * FROM {{ cross_project_ref('finance_project', 'finance_dataset', 'custom_table') }}
```

### 8.3 Direct Project Reference

For environment-conditional logic:

```sql
{% if is_production() %}
    SELECT * FROM `mycompany-prod-consolidated.finance.summary`
{% else %}
    SELECT * FROM `{{ get_env_project_id() }}.{{ get_env_dataset_prefix() }}_finance.summary`
{% endif %}
```

---

## 9. Troubleshooting

### 9.1 Source Not Found

**Error**: `Compilation Error: source 'domain' does not have a table named 'table'`

**Solution**:
1. Verify table is defined in `_{domain}__sources.yml`
2. Run `dbt parse` to refresh manifest
3. Check spelling matches exactly

### 9.2 Project/Dataset Resolution Error

**Error**: `Not found: Dataset/Table`

**Solution**:
1. Verify `source_projects` mapping in `dbt_project.yml`
2. Check environment overrides if applicable
3. Verify BigQuery permissions

### 9.3 Debug Source Resolution

```sql
-- Add to model to debug
SELECT
    '{{ var("source_projects")["finance_project"] }}' AS configured_project,
    '{{ get_source_project("finance_project") }}' AS resolved_project
```

---

## 10. Related Documentation

| Document | Description |
|----------|-------------|
| [01-architecture-overview.md](01-architecture-overview.md) | System architecture |
| [03-environment-configuration.md](03-environment-configuration.md) | Environment setup |
| [04-development-guide.md](04-development-guide.md) | Development workflows |
