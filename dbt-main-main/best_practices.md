# dbt Best Practices Guide

This document consolidates best practices for the J.Crew dbt project based on confluence documentation, dbt_project_evaluator package standards, and dbt Labs recommendations.

## Table of Contents

1. [Project Structure](#project-structure)
2. [Naming Conventions](#naming-conventions)
3. [Layer Architecture](#layer-architecture)
4. [Model Configuration](#model-configuration)
5. [Testing Strategy](#testing-strategy)
6. [Documentation Standards](#documentation-standards)
7. [Environment Management](#environment-management)
8. [Code Quality](#code-quality)
9. [Development Workflow](#development-workflow)

## Project Structure

### Directory Organization

```
dbt_project.yml
profiles.yml                     # Project-specific profiles (not in user home)
requirements.txt
.env                            # Environment variables (DO NOT commit)
env.sample                      # Template for environment setup

models/
├── staging/
│   └── <source-name>/
│       ├── _src_<source-name>.yml
│       ├── _stg_<source-name>.yml
│       └── stg_<source>__<table>.sql
├── intermediate/
│   └── <business-domain>/
│       ├── _<business-domain>.yml
│       └── int_<entity>__<verb>.sql
├── marts/
│   └── <business-domain>/
│       ├── _<business-domain>.yml
│       ├── _<business-domain>_docs.md
│       └── mrt_<entity>.sql
├── utilities/
│   ├── _ref_dates.yml
│   └── ref_dates.sql
├── audits/
│   ├── _ctrl_<resource>.yml
│   └── ctrl_<resource>.sql
└── legacy/                     # Temporary refactoring zone

macros/
├── <subject-folder>/           # Subject-specific macros
├── utilities/                  # Project-wide macros
└── staging/
    └── <source-name>/          # Source-specific macros

snapshots/
├── _snapshot_<resource>.yml
└── snapshot_<resource>.sql

tests/
├── generic/
└── <folder-name>/              # Tests organized by model location

seeds/
└── reference/

scripts/                        # STRTA convention
```

### Key Principles

- **Medallion Architecture**: Bronze (sources) → Silver (staging) → Gold (marts)
- **Single Direction Flow**: Only staging models query sources; downstream models query staged data
- **Business-Centric Organization**: Intermediate and marts organized by business domain
- **Convention over Configuration**: Use project-level defaults, override only when necessary

## Naming Conventions

### Model Naming Patterns

| Layer | Pattern | Example | Enforcement |
|-------|---------|---------|-------------|
| Sources | `_src_<source-name>.yml` | `_src_salesforce.yml` | Manual |
| Staging | `stg_<source>__<entity>.sql` | `stg_salesforce__accounts.sql` | Pre-commit hook |
| Intermediate | `int_<entity>__<verb>.sql` | `int_opportunities__aggregated_to_accounts.sql` | Pre-commit hook |
| Marts | `<entity>.sql` | `customer_lifetime_value.sql` | Manual |
| Control Reports | `ctrl_<complete_table_name>.sql` | `ctrl_t_store.sql` | Manual |
| Snapshots (Source) | `snapshot_<source>__<resource>.sql` | `snapshot_sharepoint__t_sap_hana_forecast_updates.sql` | Manual |
| Snapshots (Marts) | `snapshot__<resource>.sql` | `snapshot__store_comp.sql` | Manual |

### Column Naming Standards

**General Guidelines**:
1. Use `snake_case` for all column names
2. Write columns in lowercase in dbt code (Snowflake converts to UPPERCASE)
3. Avoid renaming columns multiple times without transformations
4. Never quote columns unless required for consumer needs
5. Use descriptive names that end consumers understand
6. Avoid abbreviations except for approved list

**Approved Abbreviations** (preferred over written forms):

| Abbreviation | Meaning | Example/Notes |
|--------------|---------|---------------|
| `asn` | Advance Shipment Notice | Purchase order tracking |
| `comp` | Comparable/Comparison | `store_comp` |
| `ean` | European Article Number | `eanupc` |
| `gl` | General Ledger | `gl_account_id` |
| `icx` | Intra-company Transfer | |
| `ly` | Last Year | Widely used in reporting |
| `ty` | This Year | Widely used in reporting |

**Examples of Good vs Bad Naming**:

| Avoid | Use |
|-------|-----|
| `ztrff_typ` | `traffic_forecast_ty` |
| `postal_cd` | `postal_code` |
| `distr_chan` | `distribution_channel` |
| `str_nr` | `store_number` |

### SAP-Specific Naming Conventions

**Master data requirement**: Follow approved names in `docs/glossaries/sap/columns.yml` (see [`docs/README.md`](docs/README.md)) when modeling SAP staging columns. Also take into account approved names in SAP_DBT_Columns_Master_List.xlsx

**Document Columns**:
- **Document Identity Fields**: `<table_subject_area>_document_id`
  - Example: `VBELN` → `sales_document_id`
- **Line Item Numbers**: `<table_subject_area>_line_item_id`
  - Example: `ZEILE` → `material_line_item_id`
- **Document Attributes**:
  - Single document type on table: Can use generic names like `document_type`
  - Multiple document types: Prefix with subject area like `material_document_year`
  - **Default to more precise naming when in doubt**

### Schema Naming

| Environment | Pattern | Example |
|-------------|---------|---------|
| Production | `PROD_<purpose>` | `PROD_NORMALIZED`, `PROD_DATASTORE` |
| Development | `DBT_<developer>` | `DBT_EFERGUSON` |
| QA/Review | Ephemeral | Torn down after merge |

### Documentation Files

| Layer | Pattern | Example |
|-------|---------|---------|
| Staging | `_<source>_docs.md` | `_salesforce_docs.md` |
| Intermediate | `_int_<subject>_docs.md` | `_int_finance_docs.md` |
| Marts | `_<subject>_docs.md` | `_finance_docs.md` |

## Layer Architecture

### Staging Layer (Silver)

**Purpose**: Normalize and clean raw data for downstream consumption

**Standards**:
- **Materialization**: Views (default)
- **Database**: `PROD_NORMALIZED`
- **Schema**: `stg_<source>` (each source gets its own schema)
- **Transformations**: Light cleaning only
  - Column renaming and type casting
  - Basic computations (cents to dollars, text case standardization)
  - Categorizations and bucketing
  - NULL vs empty string handling (convert only for performance with semantic justification)
- **1:1 Relationship**: One staging model per source table
- **Testing**: Heavy testing layer - validate all assumptions about source data
- **Naming**: Follow `stg_<source>__<entity>` pattern (enforced by pre-commit)

**NULL vs Empty String Guidance**:
- SAP tends to use empty strings by default
- Only convert empty strings to NULLs if:
  1. There's a performance issue justifying conversion
  2. There's NO semantic difference between NULL and empty string
- Snowflake optimizes NULL searches over empty string searches

### Intermediate Layer

**Purpose**: Business logic and complex transformations

**Standards**:
- **Materialization**: Ephemeral (default), view for intraday models
- **Database**: `PROD_DATASTORE`
- **Schema**: `intermediate` or `int_<domain>`
- **Purpose**: Break down complex mart logic into readable, testable components
- **Naming**: Follow `int_<entity>__<verb>` pattern (enforced by pre-commit)
- **Requirement**: If intermediate folder exists, corresponding marts folder must exist

### Marts Layer (Gold)

**Purpose**: Final business-ready tables for end users

**Standards**:
- **Materialization**: Tables (default)
- **Database**: `PROD_DATASTORE`
- **Schema**: `marts` or domain-specific
- **Quality**: Only peer-reviewed, QA-validated code
- **Contract**: External contract for downstream consumers
  - Non-breaking changes allowed without notice
  - Breaking changes require consumer notification
- **Performance Considerations**:
  - Small, flexible data: Views
  - Large, frequently accessed data: Tables
- **Naming**: Named after the objects modeled (e.g., `store.sql`)

## Model Configuration

### Materialization Strategy

**Default Strategy**:
1. **Staging & Utilities**: View
2. **Intermediate**: Ephemeral
3. **Marts**: Table
4. **Audits/Control Reports**: View

**Performance-Based Overrides** (in order of complexity):
1. View → Table → Incremental

**Configuration Precedence**:
1. `dbt_project.yml` (lowest)
2. Model `config` block (highest)

**Example Override**:
```sql
-- Override for performance
{{
  config(
    materialized="table"
  )
}}
```

### Configuration Best Practices

- Place config blocks at the top of model files
- Use project-level defaults in `dbt_project.yml`
- Override only when necessary
- Document performance reasoning for overrides

## Testing Strategy

### Testing Philosophy

**Requirements**:
- Minimum 2 tests per model (enforced by pre-commit)
- Test failures block downstream execution
- Heavy testing in staging, selective testing in marts

### Testing Priority Levels

**Level 1 - Always Required**:
- `unique` tests on primary keys (natural, surrogate, or table-level)
- `not_null` on natural keys
- `relationship` tests for referential integrity
- `expect_table_columns_to_contain_set` for schema validation
- `at_least_one` for outer join validation

**Level 2 - Important Business Logic**:
- `accepted_values` for categorical data
- `expression_is_true` for business rules
- Pattern matching for formatted strings (`expect_column_values_to_match_regex`)
- Custom tests for complex business logic

**Level 3 - Nice to Have**:
- Aggregate anomaly detection
- Source data quality validation
- Non-priority column validations

### Test Sources (in priority order)

1. **dbt Built-in Tests**: `unique`, `not_null`, `accepted_values`, `relationship`
2. **dbt Package Tests**: 
   - dbt_utils
   - dbt_expectations
3. **Custom Tests**: Generic or singular use cases

### Advanced Testing Features

**Uniqueness Testing Options**:
- Natural key (single column)
- Surrogate key (using `dbt_utils.generate_surrogate_key`)
- Table-level uniqueness (multiple columns)
- Performance optimization with `where` clauses for large tables

**Useful Package Tests**:
- `at_least_one`: Validates outer joins
- `expression_is_true`: Business logic validation
- `recency`: Recent data validation
- `relationships_where`: Conditional referential integrity
- `expect_column_value_lengths_to_be_between`: String format validation

### Test Coverage Strategy

- Test columns in staging layer; avoid re-testing unchanged columns in marts
- Use `where` clauses to limit test scope on large tables
- Balance test coverage with compute costs
- Test recent data subsets for expensive validations

### Control Reports

**Purpose**: Validate data consistency between legacy and new implementations

**Process**:
1. Define scope and key metrics to compare
2. Create comparison model joining legacy and new data
3. Generate report showing discrepancies
4. Apply `dbt_expectations.expect_table_row_count_to_be_between` test
5. Target: 0 rows = 100% match

**Example**:
```yaml
tests:
  - dbt_expectations.expect_table_row_count_to_be_between:
      min_value: 0
      max_value: 3000  # Acceptable variance threshold
      config:
        severity: "error"
```

## Documentation Standards

### Documentation Requirements

- All models require descriptions (enforced by pre-commit)
- All columns require descriptions
- Use doc blocks for reusable definitions
- Follow cascading doc block usage: staging → intermediate → marts

### Doc Block Strategy

**Usage Trigger**: When same column definition used in multiple places

**File Organization**:
- One doc block file per staging subdirectory
- One per mart subject
- One per intermediate subject (when needed)

**Naming Convention**:
- Staging: `[source-name]_[column-name]`
- Intermediate/Mart: `[subject-name]_[column-name]`

**Cascading Usage**:
- Staging models: Reference only their respective doc blocks
- Intermediate models: Can reference staging or intermediate doc blocks
- Mart models: Can reference from all three layers

**Example**:
```markdown
{% docs POSP_Organization_ID %}
Unique identifier of an organization within the POSP data system
{% enddocs %}
```

## Environment Management

### Environment Definitions

- **Production**: Stable environment for end users
- **QA/Review**: Production-like testing environment (ephemeral)
- **Development**: Individual developer sandboxes

### Environment Schema Strategy

**Production Environment**:
```
GA360                           # Raw/Source Database (Bronze)
PROD_BI                         # BI Team Data Warehouse (Gold)
├── <business-centric-schema>
│   └── [FCT_, DIM_, RPT_] tables
PROD_DATASTORE                  # Gold layer marts and intermediate views
├── marts
│   ├── MRT_TOTAL_TRAFFIC (table)
│   └── INT_TRAFFIC (view)
PROD_META_DATA                  # dbt project metadata
├── MRT_ARTIFACTS
└── MRT_DBT_PROJECT_EVALUATOR
PROD_NORMALIZED                 # Clean silver layer data
├── <source-schema>
│   └── [source-centric-table-names]
└── SEEDS
```

**Development Environment**:
```
DBT_DEV
└── DBT_<developer-account-name>
    └── [tables with schema prefixes]
```

### Deployment Strategy

- Production code pulled from `main` branch
- QA environment built on merge requests
- Full test suite validation before production deployment
- 99.999% uptime target for production

## Code Quality

### Pre-commit Hooks

**Enforced Standards**:
- Naming convention compliance (staging and intermediate layers)
- Minimum test requirements (2 tests per model)
- Documentation completeness
- SQL formatting (sqlfluff)

**Commands**:
```bash
# Install hooks
pre-commit install

# Run all hooks
pre-commit run --all-files

# Fix SQL formatting
sqlfluff fix
sqlfluff lint
```

### SQL Style

- Follow project's sqlfluff configuration
- Use consistent indentation and formatting
- Avoid complex nested queries - break into intermediate models
- Use meaningful aliases
- Comment complex business logic

### Package Management

**Evaluation Package**: `dbt_project_evaluator`
- Automated best practice auditing
- Enable via `DBT_EVALUATE=true` environment variable
- Custom configuration in `dbt_project.yml` to disable non-applicable checks

**Currently Disabled Checks**:
- Model fanout (intentionally disabled)
- Documentation coverage (covered by dbt-checkpoint)
- Public models without contracts (contracts not yet implemented)
- Source/model directories (future enhancement)
- Test coverage (covered by dbt-checkpoint)

## Development Workflow

### Essential Commands

**Setup**:
```bash
script/bootstrap              # Development environment setup (requires sudo)
cp env.sample .env           # Configure environment
dbt deps                     # Install packages
pre-commit install          # Install hooks
```

**Development**:
```bash
dbt run                      # Execute transformations
dbt test                     # Run all tests
script/test --select "model" # Test specific model
dbt build                    # Run + test in dependency order
```

**Documentation**:
```bash
script/docs                  # Generate and serve docs
dbt docs generate && dbt docs serve
```

**Quality Checks**:
```bash
sqlfluff fix                 # Auto-fix SQL issues
sqlfluff lint               # Check formatting
dbt debug                   # Verify connections
```

### Build Order of Operations

When running `dbt build`:
1. Contract enforcement on the model
2. Model materialization
3. All tests attached to the model
4. Moves to downstream nodes only if all checks pass

**Failure Behavior**: Test failures in upstream models stop execution of downstream dependencies.

### Git Workflow

**Branch Strategy**:
- Main branch: `main`
- Feature branches: `feature/<description>`
- QA environment created on merge requests

**Commit Guidelines**:
- Only commit when explicitly requested
- Run linting and type checking before commits
- Use descriptive commit messages
- Include co-authorship attribution when using AI assistance

## File Organization Best Practices

### Macro Organization

**Root Level**:
- `generate_database_name.sql` (overrides dbt default)
- `generate_schema_name.sql` (overrides dbt default)

**Staging Subdirectory**:
- Source-specific macros only
- Create subdirectory only when macros exist for that source

**Utilities Subdirectory**:
- Project-wide macros
- Non-data-transformation utilities
- Files kept at base level

**Subject Folder Subdirectory**:
- Business domain-specific macros
- Named after the domain (e.g., "core", "finance")
- Contains specific data transformations

### Snapshot Organization

- All snapshots at root of snapshots directory
- Use timestamp strategy as highest priority
- Check strategy only when limited to specific columns

### Test Organization

**Structure**:
```
tests/
├── generic/                    # Custom generic tests
└── <folder-name>/             # Matches model location
    └── singular_tests.sql
```

**Placement Rule**: Singular tests placed in folder matching where they're first used.

---

## Best Practices Summary

1. **Follow the medallion architecture**: Bronze → Silver → Gold
2. **Test heavily in staging**: Validate all source assumptions
3. **Document everything**: Models, columns, and business logic
4. **Use conventions**: Follow established naming and structure patterns
5. **Optimize materialization**: Start simple, optimize for performance
6. **Validate changes**: Use control reports for legacy migrations
7. **Maintain quality**: Use pre-commit hooks and automated testing
8. **Environment isolation**: Keep development, QA, and production separate
9. **Version control**: Use meaningful commits and branch naming
10. **Performance awareness**: Consider compute costs in testing strategy

---

## References

- [dbt Best Practices](https://docs.getdbt.com/guides/best-practices)
- [dbt Testing Guide](https://docs.getdbt.com/docs/build/data-tests)
- [dbt Documentation Guide](https://docs.getdbt.com/docs/build/documentation)
- [dbt Project Evaluator](https://github.com/dbt-labs/dbt-project-evaluator)
- [STRTA Scripts](https://github.com/github/scripts-to-rule-them-all)