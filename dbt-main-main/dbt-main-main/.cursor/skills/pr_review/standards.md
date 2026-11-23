# PR review standards (sections A-K)

Referenced by SKILL.md. Apply every section to a full review. Sub-prompt checklists are at the bottom.

---

## A. YAML and files

- Every new `.sql` model needs a sibling `_<model-name>.yml` in the same directory (model description, columns, tests where needed).
- Every new macro under `macros/` needs documentation in a sibling or shared `.yml` (name, description, arguments).
- Column names in yml must match what the `.sql` **returns after aliases and renames** - not source column names.
- Every SQL output column appears in yml; every yml column exists in SQL output.
- `data_type` in yml must match SQL casting (e.g. `TO_DATE(...)` → `date`, not `timestamp_ntz`).
- Analyze code and suggest tests. Recommend removing redundant tests (e.g. `not_null` already tested upstream and nullability is unchanged) unless the redundant test is the only test in the model. Use `data_tests` key, not deprecated `tests`.

---

## B. Naming and documentation

- Use standard DE column names for the same business entity across models unless context genuinely differs. Align with peer models in the same domain and SAP glossary / CI naming. Rules for a good column name:
  1. Snake case, all lowercase.
  2. Descriptive names - reasonable verbosity over shorthand.
  3. Avoid acronyms unless industry standard (UPC, ASN, etc.).
  4. Rename source columns considering business concept in fashion retail context and peer models.
  5. Use a domain prefix when the same field plays different roles (`document_*`, `purchase_*`, `sales_*`, `pricing_*`).
  6. Multi-document-type tables: prefix attributes with subject area (`material_document_year`, `sales_document_type`). Single-document-type tables: subject prefix optional.
  7. Suffixes: `_id` identifiers/FKs; `_number` document/line numbers; `_code`/`_type` coded values; `_indicator` when not converted to boolean; `_is` when converted to boolean; `_at`/`_date` time fields.
  8. Prefer specificity over shorthand (e.g. `bill_of_material_id` not `bom_id`).
  9. Before inventing a name check in order: `docs/glossaries/sap/columns.yml`, peer `stg_*` models in same folder, `_<domain>_docs.md`, SAP CI. Flag as **Blocking** if new SAP staging name is not added to `docs/glossaries/sap/columns.yml`.
  10. Same business entity → same column name across `edw/`; document in PR when context genuinely differs.
  11. **SAP rename justification:** PR description must state source field, proposed name, one-sentence definition, why shorter alias was not used, and glossary/peer precedent. Flag missing justification under **Design questions** (not Blocking unless conflicts with glossary or CI).
  12. No redundant same-name re-aliases (`order_type AS order_type`).
  13. Expand abbreviations: `oh` → `on_hand`, `_u` → `_units`, `po` → `purchase_order`. Avoid misleading renames without stakeholder confirmation.
  14. **Doc block validation (cascade and naming):**
     - **Waterfall by layer** - do not reference doc blocks from a higher layer than the model:
       - **Staging** (`stg_*`): only blocks from that staging subdirectory (e.g. `_sap_docs.md`).
       - **Intermediate** (`int_*`): staging blocks in same subject area **or** intermediate blocks in that folder (e.g. `_int_finance_docs.md`).
       - **Mart** (`dim_*`, `fact_*`): staging, intermediate, **or** mart blocks.
     - **Flag** doc() references that break the cascade.
     - **File naming** (same folder as models): staging/mart → `_[subject]_docs.md`; intermediate → `_int_[subject]_docs.md`.
     - **Block naming**: staging → `[source]_[column_name]` (e.g. `sap_client_id`); int/mart → `[subject]_[column_name]` (e.g. `finance_revenue_amount`).

- Align entity columns with DE standards; do not keep source jargon when a team standard exists (e.g. `store_number` not `plant`).
- Document source system and nullability for any `_id` column in yml description.
- Prefer doc() references over inline descriptions when a doc block exists. Create a new `_docs.md` file only when the description will be reused across models.
- Recommend functional descriptions with business meaning. Use best judgment - not every column needs a long story. Reference examples below.

### Description examples

**1. `client_id`** - tells original system meaning and legacy name

- Bad: 'Client Identifier', 'Client ID', 'ID of a client'
- Good: 'In SAP, the client_id is the highest organizational level, serving as a logical partition of the SAP environment. J.Crew uses one client_id: 200. Original Name: MANDT'

**2. `document_status`** - describes what each status value means

- Bad: 'Current status of document'
- Good: 'Release status of a purchase document. Blank = no release required. 0 = not started. 1 = partially released. 2 = fully released. 3 = rejected. Legacy SAP Name: STATU'

**3. `condition_type`** - explains relationship to a sibling column

- Bad: 'type of condition'
- Good: 'Category of pricing condition. Determines the context of condition_rate. E.g. condition_type PR00 with condition_rate 50 means $50 base price per unit. Original column: kschl'

**4. `session_key`** - lists constituent columns used to build the key

- Bad: 'session identifier'
- Good: 'Unique identifier for each session, generated from client_key and GA session_id'

**5. `updated_at`** - states which system the date comes from

- Bad: 'record updated date'
- Good: 'Timestamp at which the record was last updated in the source SAP system.'

**6. `style_id`** - scopes the ID within product hierarchy

- Bad: 'style identifier'
- Good: 'Generic item ID without size or color. style_id STY12 → STY12BLK (with color) → STY12BLK32 (material_id with size). Legacy SAP Name: satnr'

- Coded columns (status, order_type, flags): document known values, explain difference between similar columns, note which system generates them and whether they can be null.

---

## C. Staging layer

**Connector metadata (Fivetran, SNPGlue, and similar loaders under `models/edw/`):**

| Source column / pattern | Staging handling |
|-------------------------|------------------|
| `_fivetran_synced` | Rename to `last_synced_at`; reuse doc block |
| `_fivetran_deleted` | Filter out; do not expose unless strong reason |
| `_fivetran_id` | Drop from SELECT, GROUP BY, yml unless confirmed need |
| SNPGlue delete flags (e.g. gldeflag) | Use `is_deleted` macro pattern instead of raw source flag |

Apply same principles to other connector metadata: rename sync timestamps consistently, filter deleted rows at staging, drop internal loader IDs unless needed.

**General staging:**

- Default materialization is `view` - no redundant `config(materialized='view')`.
- All renaming, casting, and null coalescing in staging - not intermediate/marts. Prefer `try_to_date()` over `to_date()` to avoid materialization breaks.
- Do not `::TYPE` a column that is already that type (e.g. `varchar_col::VARCHAR`). Identity casts add tokens, hurt readability, and add a red herring when troubleshooting.
- No aggregation in staging unless unclean data or no downstream need for row-level data; document why in SQL.
- No data filtering in staging model using WHERE unless due to unclean/invalid/deleted source data; justify with a clear code comment.
- Deduplication via `SELECT DISTINCT` not `GROUP BY` unless there is a strong syntactic reason.
- Keep raw source column followed by derived categorization for readability and downstream reference.
- Avoid intermediate models for 1-2 simple CASE transforms; do in staging itself unless strong dbt design reason.
- No bare `SELECT *` in intermediate/marts when referring to an upstream model for the first time; use explicit columns or `dbt_utils.star` with `except`.
- Suggest removing commented-out dead code before merge unless kept for future consideration (document that in a comment).

Compare peer staging models in the same source folder for materialization, connector handling, and naming patterns.

---

## D. Grain, keys, and tests

- Clear grain statement on every staging model.
- Single-column grain → `unique` on pk/surrogate. Multi-column → `dbt_utils.unique_combination_of_columns` (not single column wrapped in combination test).
- Surrogate built in final CTE/SELECT where grain is explicit - not intermediate CTEs at risk of collision.
- Natural keys for surrogate hash must not be nullable.
- PK / grain columns only - not measures (counts, amounts).
- FK-like columns → `relationships` or `relationships_where` when parent model exists.
- PK/surrogate columns first in SELECT for readability.
- No Fivetran/SNPGlue metadata in business grain.
- Stated PR grain must match actual `GROUP BY` or unique keys.

---

## E. SQL style and flags

- `GROUP BY` uses aliases or `GROUP BY ALL` - never positional indexes (`GROUP BY 1, 2`).
- Uppercase SQL keywords and function names; consistent within file.
- Reuse CTEs - do not duplicate the same source CTE.
- Source indicator fields (e.g. SAP X/null, gldeflag) → booleans via team macros (`general_indicator_flag`, `is_deleted`, etc.) in staging; names start with `is_`; use `true`/`false`.
- CASE: include ELSE unless null is intentional and documented; comment above complex CASE; prefer `IFF` for binary logic.

---

## F. Filters, constants, and incremental

- No hard-coded dates in WHERE/JOIN without a comment; prefer `DATEADD` / `CURRENT_DATE()`; temporary dates as named constants at top of file.
- Code comment and YAML comment on non-obvious WHERE filters (far-future dates, status codes, connector exclusions, known data quality issues).
- Always `ref()` / `source()` - never raw table/schema names.
- Incremental: filter on earliest large `ref()`/`source()` or CTE - not only final SELECT. Do not use a CTE alone as the incremental boundary.

---

## G. UNION

- Prefer `UNION ALL` unless deduplication is required (comment if using `UNION`).
- All branches: same column order, compatible types, explicit column lists - not `SELECT *`.

---

## H. Sources and freshness

- Fivetran: `loaded_at_field: _fivetran_synced`.
- `warn_after` / `error_after` only when update cadence is known; else `freshness: null` instead of a large day value.
- Flag freshness that could block the whole pipeline on stale sources.
- Source/table descriptions: business system, integration partner, grain - not just table names.

---

## I. Project config (`dbt_project.yml`)

- A newly created folder must be defined in `dbt_project.yml` under appropriate parent.
- `+schema: "stg_<source>"` and tags consistent with sibling folders under the same parent.
- No redundant `+group` if inherited from parent.
- No cluster keys on staging views.

---

## J. PR description vs code

- File names, column counts, materialization (view vs table), and grain in description match actual code.
- Flag copy-paste errors in model titles or column descriptions.

---

## K. Layer and dimensional hygiene

First-pass structural checks - flag for **Design questions** when judgment is needed; do not treat as Blocking unless clearly wrong.

- Model yml description states grain in one sentence (e.g. 'one row per PO line').
- Staging: clean, rename, light filter only - no business metrics or domain-specific rollups unless justified in C.
- Marts and intermediate models use `ref()`/`source()` through staging - not raw tables bypassing the DAG.
- Intermediate models have a clear reusable purpose in yml (bridge, enrichment, shared transform) - not one-off glue unless documented.
- Model path matches layer (`staging/`, `intermediate/`, `marts/`) and domain folder conventions.
- Materialization matches layer defaults (staging view, mart table) unless PR explains the exception.
- Dimension models should not hold repeatable measures (sums, counts) - those belong on facts.
- Conformed entities use consistent column names across facts and dimensions (ties to section B).
- Flag joins that multiply grain without comment (fan-out risk) - raise as design question.
- Incremental models: `unique_key` and strategy documented in yml or PR description when not obvious from code.

---

## Scoped review checklists

### Staging `.sql`

Apply sections A-K, then verify:

- [ ] Connector metadata: sync timestamp renamed, deleted filtered, internal loader IDs dropped if not needed
- [ ] Renaming/casting only in staging; no identity `::TYPE` casts on columns already that type; DE naming aligned with peer models; abbreviations expanded
- [ ] Aggregation justified; `SELECT DISTINCT` when deduping without aggregates
- [ ] Raw + derived categorization columns both present
- [ ] `general_indicator_flag` / `is_*` booleans; CASE has ELSE where needed
- [ ] Incremental filter on early CTE/ref, not only final SELECT
- [ ] UNION branch column order and types aligned; no redundant `materialized='view'`
- [ ] Non-obvious filters commented; no dead commented code

### `_<model>.yml`

Apply sections A, B, D, then verify:

- [ ] Sibling yml exists for every new `.sql` model
- [ ] Full yml/sql column parity; `data_type` matches casts
- [ ] Doc blocks and functional descriptions; coded column value meanings documented
- [ ] Similar columns differentiated; nullability noted where relevant
- [ ] Correct grain test (`unique` vs `unique_combination_of_columns`); no measures in grain
- [ ] `relationships` on FK columns
- [ ] No copy-paste description errors

### `_src_*.yml`

Apply section H, then verify:

- [ ] Database, schema, source name correct
- [ ] Business system and integration context in descriptions
- [ ] Table grain and contents described
- [ ] Freshness on `_fivetran_synced` where applicable; `freshness: null` if cadence unknown

### `dbt_project.yml`

Apply section I, then verify:

- [ ] `+schema` / tags match folder patterns
- [ ] No redundant `+group`
- [ ] Config consistent with sibling folders under the same parent
