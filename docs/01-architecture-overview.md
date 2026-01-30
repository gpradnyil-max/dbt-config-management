# Architecture Overview

## Document Information

| Attribute | Value |
|-----------|-------|
| Document Type | Technical Architecture |
| Version | 1.0 |
| Last Updated | 2024 |

---

## 1. Executive Summary

This dbt project implements a **multi-source, multi-environment analytics platform** designed to:

- Consolidate **50+ BigQuery source tables** from various projects and datasets
- Support **10+ logical environments** (DEV, UAT, CDEV, PROD variants)
- Enable **environment-aware source resolution** without code duplication
- Provide **cross-project querying** capabilities with dynamic configuration

---

## 2. High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           SOURCE BIGQUERY PROJECTS                          │
├─────────────────┬─────────────────┬─────────────────┬─────────────────────────┤
│  Finance        │  CRM            │  Marketing      │  Operations            │
│  Project        │  Project        │  Project        │  Project               │
│  (20+ tables)   │  (20+ tables)   │  (18+ tables)   │  (18+ tables)          │
├─────────────────┴─────────────────┴─────────────────┴─────────────────────────┤
│                           Data Lake Project        │  External Project       │
│                           (11+ tables)             │  (10+ tables)           │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                         ENVIRONMENT CONFIGURATION                           │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐           │
│  │  DEV1   │  │  DEV2   │  │  UAT1   │  │  CDEV1  │  │  PROD   │  ...      │
│  │ Project │  │ Project │  │ Project │  │ Project │  │ Project │           │
│  └─────────┘  └─────────┘  └─────────┘  └─────────┘  └─────────┘           │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                              DBT LAYERS                                     │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  STAGING LAYER                                                       │   │
│  │  • Source-conformed models                                           │   │
│  │  • 1:1 mapping with source tables                                    │   │
│  │  • Light transformations (renaming, typing, filtering)               │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  INTERMEDIATE LAYER                                                  │   │
│  │  • Cross-domain joins                                                │   │
│  │  • Business logic implementation                                     │   │
│  │  • Customer 360, Revenue Attribution                                 │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  MARTS LAYER                                                         │   │
│  │  • Business-ready aggregates                                         │   │
│  │  • KPI calculations                                                  │   │
│  │  • Optimized for BI tools                                            │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  REPORTING LAYER                                                     │   │
│  │  • Executive dashboards                                              │   │
│  │  • Cross-project analysis                                            │   │
│  │  • Advanced use cases                                                │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Directory Structure

```
dbt-config-management/
│
├── dbt_project.yml              # Core configuration + environment definitions
├── profiles.yml                 # BigQuery connection profiles
├── packages.yml                 # dbt package dependencies
│
├── docs/                        # Technical documentation
│   ├── 01-architecture-overview.md
│   ├── 02-source-management.md
│   ├── 03-environment-configuration.md
│   └── 04-development-guide.md
│
├── vars/                        # Environment-specific variable files
│   ├── env_dev.yml
│   ├── env_uat.yml
│   └── env_prod.yml
│
├── macros/                      # Custom Jinja macros
│   ├── env_utils.sql            # Environment utilities
│   └── source_utils.sql         # Source resolution utilities
│
├── models/
│   ├── staging/                 # Source-conformed models
│   │   ├── finance/
│   │   │   ├── _finance__sources.yml
│   │   │   ├── _finance__models.yml
│   │   │   ├── stg_finance__gl_accounts.sql
│   │   │   └── stg_finance__transactions.sql
│   │   ├── crm/
│   │   ├── marketing/
│   │   ├── operations/
│   │   ├── datalake/
│   │   └── external/
│   │
│   ├── intermediate/            # Cross-domain business logic
│   │   ├── _intermediate__models.yml
│   │   ├── int_customer_360.sql
│   │   └── int_revenue_by_source.sql
│   │
│   ├── marts/                   # Business aggregates
│   │   ├── _marts__models.yml
│   │   └── mart_executive_dashboard.sql
│   │
│   └── reporting/               # Executive reports
│       └── rpt_cross_project_analysis.sql
│
├── tests/                       # Custom data tests
├── seeds/                       # Static reference data
├── snapshots/                   # SCD Type 2 snapshots
└── analyses/                    # Ad-hoc analyses
```

---

## 4. Key Design Decisions

### 4.1 Centralized Environment Configuration

**Decision**: Store all environment configurations in `dbt_project.yml` under the `vars` section.

**Rationale**:
- Single source of truth for all environment settings
- Easy to audit and version control
- No external configuration files required
- Supports environment-specific source project overrides

**Implementation**:
```yaml
# dbt_project.yml
vars:
  environments:
    dev1:
      project_id: mycompany-dev-001
      dataset_prefix: dev1
      gcs_bucket: gs://mycompany-dev1-data
      source_project_overrides: {}
```

### 4.2 Dynamic Source Resolution

**Decision**: Use custom macros for environment-aware source project resolution.

**Rationale**:
- Source tables may exist in different projects per environment
- UAT/PROD may need to point to production source systems
- Avoids code duplication across environments

**Implementation**:
```sql
-- Macro resolves project based on environment
{{ get_source_project('finance_project') }}
-- Returns: mycompany-finance-dev (in dev)
-- Returns: mycompany-finance-prod (in prod)
```

### 4.3 Layered Model Architecture

**Decision**: Implement staging → intermediate → marts → reporting layers.

**Rationale**:
- Clear separation of concerns
- Staging models are reusable across domains
- Intermediate layer handles complex cross-domain joins
- Marts are optimized for end-user consumption

### 4.4 Environment Metadata in Models

**Decision**: Include environment metadata columns in all models.

**Rationale**:
- Enables debugging and auditing
- Tracks which environment/project generated the data
- Useful for data lineage and troubleshooting

**Implementation**:
```sql
SELECT
    ...,
    '{{ var("env") }}' AS _dbt_environment,
    '{{ get_env_project_id() }}' AS _target_project
```

---

## 5. Data Flow

```
┌──────────────────────────────────────────────────────────────────────────┐
│                           DATA FLOW DIAGRAM                               │
└──────────────────────────────────────────────────────────────────────────┘

[Source: Finance Project]     [Source: CRM Project]     [Source: Ops Project]
        │                            │                           │
        ▼                            ▼                           ▼
┌───────────────┐           ┌───────────────┐           ┌───────────────┐
│ stg_finance__ │           │  stg_crm__    │           │stg_operations_│
│ gl_accounts   │           │  accounts     │           │   orders      │
│ transactions  │           │  opportunities│           │               │
└───────┬───────┘           └───────┬───────┘           └───────┬───────┘
        │                           │                           │
        └───────────────────────────┼───────────────────────────┘
                                    │
                                    ▼
                    ┌───────────────────────────────┐
                    │      INTERMEDIATE LAYER       │
                    │  ┌─────────────────────────┐  │
                    │  │   int_customer_360      │  │
                    │  │   (CRM + Finance +      │  │
                    │  │    Ops + Marketing)     │  │
                    │  └─────────────────────────┘  │
                    │  ┌─────────────────────────┐  │
                    │  │ int_revenue_by_source   │  │
                    │  │   (Finance + CRM +      │  │
                    │  │    Marketing + Ops)     │  │
                    │  └─────────────────────────┘  │
                    └───────────────┬───────────────┘
                                    │
                                    ▼
                    ┌───────────────────────────────┐
                    │         MARTS LAYER           │
                    │  ┌─────────────────────────┐  │
                    │  │ mart_executive_dashboard│  │
                    │  │   (Daily KPIs from      │  │
                    │  │    all domains)         │  │
                    │  └─────────────────────────┘  │
                    └───────────────┬───────────────┘
                                    │
                                    ▼
                    ┌───────────────────────────────┐
                    │       REPORTING LAYER         │
                    │  ┌─────────────────────────┐  │
                    │  │rpt_cross_project_analysis│ │
                    │  └─────────────────────────┘  │
                    └───────────────────────────────┘
```

---

## 6. Technology Stack

| Component | Technology | Purpose |
|-----------|-----------|---------|
| Data Warehouse | Google BigQuery | Primary data platform |
| Transformation | dbt (data build tool) | SQL-based transformations |
| Version Control | Git | Code versioning |
| CI/CD | GitHub Actions / GitLab CI | Automated deployments |
| Storage | Google Cloud Storage | External data, exports |
| Authentication | OAuth / Service Accounts | BigQuery access |

---

## 7. Security Considerations

### 7.1 Access Control
- Each environment uses separate service accounts
- Service account keys stored in secure vaults (not in repo)
- Environment variables used for sensitive configuration

### 7.2 Data Isolation
- DEV/UAT environments isolated from production data
- Source project overrides control data access per environment
- No cross-environment data leakage

### 7.3 Audit Trail
- All models include environment metadata
- dbt artifacts provide execution history
- BigQuery audit logs for query tracking

---

## 8. Performance Considerations

### 8.1 Partitioning Strategy
- Date-based partitioning on transaction tables
- Monthly granularity for historical data
- Daily granularity for recent data

### 8.2 Clustering
- Cluster by frequently filtered columns
- Example: `customer_id`, `account_id`, `order_status`

### 8.3 Incremental Models
- Used for large transaction tables
- Partition pruning for efficient updates
- Configurable lookback periods

---

## 9. Related Documentation

| Document | Description |
|----------|-------------|
| [02-source-management.md](02-source-management.md) | How to add/modify sources |
| [03-environment-configuration.md](03-environment-configuration.md) | Environment and profile setup |
| [04-development-guide.md](04-development-guide.md) | Development workflows |
