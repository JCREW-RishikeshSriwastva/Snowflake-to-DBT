# Decision Log

Resolutions to the open questions raised while analysing the 23 stored procedures. Each model design references the decision IDs below.

**Guiding rule (D01):** The DBT models **fix** known defects instead of copying them. Every fix that changes reported numbers is marked **Δ** below. Before cut-over, legacy procedures and DBT models run in parallel for one weekly cycle. Differences must be explained by a Δ decision, or reconciliation fails.

Legend: **Δ** = reported values change vs. the legacy table · **Schema** = column / row structure changes · **Test** = assumption verified by a DBT test at build time.

---

## Cross-cutting

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D01 | Fix defects or copy them for parity? | Fix in DBT; parallel run + reconciliation report listing each Δ decision | — | All |
| D02 | Three `TIMESUMMARY` copies, rolling FY−2 date dimension | All models use `dim_marketing_date` (built from `ANALYTICS."Dim Date"`). `dim_marketing_date` covers the full calendar through the end of next fiscal year; rolling windows are applied inside facts via the `fiscal_year_start_id()` macro | Schema (RPT.DATE gains rows). **Test** V1 | dim_marketing_date, all facts |
| D03 | Dev schemas in production | `DS_DEV.JOAN.ZIP_DMA_CELL` → DBT seed `zip_dma_cell` (one-time copy). FY2023 archive tables (`DS_DEV.PUBLIC.TRANSACTIONSUMMARY_*_20240308`) are **dropped**: their promo / channel rows already exist in the persisted tables seeded at cut-over (D05) | None | dim_promo, dim_ga_channel, dim_transaction_geography, fact_transaction |
| D04 | Hardcoded literals | Move to `vars` (dates, thresholds, fiscal years, excluded stores) and seeds (campaign lists, welcome emails, tier mappings, device labels) — see [shared logic](models/_shared_intermediate_logic.md) | None | All |
| D05 | Persisted surrogate keys | `dim_master_customer_key`, `dim_promo`, `dim_ga_channel`, `dim_organization`: first DBT run is seeded from the legacy table (`CREATE TABLE … CLONE`), then `full_refresh=false` | None | 4 key tables |
| D06 | Hash key compatibility | Keep every existing hash expression (BI joins on them), implemented once as macros. Only exception: GA4 geo key (D42) | None | All |
| D07 | JCCC flag domain (`'Y'` vs `1/3`) | Staging adds normalized booleans that accept both domains: `is_plcc_tender = c_plccflag = 'Y' OR TRY_TO_NUMBER(c_plccflag) IN (1,3)`, `is_cobrand_tender = c_cobrandflag = 'Y' OR TRY_TO_NUMBER(c_cobrandflag) = 1`. Raw columns stay for hash keys | Δ possible in one of the two consumers. **Test** V2 | dim_transaction_jccc, fact_coupon_usage |
| D08 | Employee definition | Coupons use "employee as of the transaction date" (`start ≤ date AND (end IS NULL OR end ≥ date)`), same as `fact_transaction."Employee Status at Transaction"`. `dim_customer."Current Employee"` stays a current-state flag | Δ coupons | fact_coupon_usage |

## Organization & Product

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D09 | `"Channel Id"`, `"Store Comp Key"`, `"Store Comp Value"` resolve to raw columns | Compute from derived values in an explicit CTE (`Channel Id`: Stores 1, Ecomm 2; comp key/value from the indicator after the closed-store `'X'` override) | Δ | dim_organization |
| D10 | Store IDs colliding across CDPs | Natural key = (`"Id"`, `"Brand Name"`); `ORGANIZATIONID` preserved on that pair | None (guard). **Test** V8 | dim_organization |
| D11 | `RPT."ORGANIZATION SUMMARY"` | Treated as legacy. Coupons `ref('dim_organization')` with a **left** join on `"Id" = transaction organizationid` and output `"Organization Id"` = store `"Id"` (same value space as `fact_transaction."Organization ID"`) | Δ (MW rows no longer dropped). **Test** V6 | fact_coupon_usage |
| D12 | Excluded stores `LBDI/LBDF/LBDM` | Kept, as var `excluded_location_store_numbers` | None | dim_organization |
| D13 | Madewell products missing | `dim_marketing_product` unions MW products from `CDP.PUBLIC.PRODUCTSUMMARY` (`"Brand"` = Madewell), keyed with the same hash `fact_transaction__mw` uses | Schema (rows added) | dim_marketing_product |
| D14 | Category fan-out | One **primary category** per product: the category with the most populated levels (level5 → level1), tie → lowest `PRODUCTCATEGORYID`. Built in `int_product_categories__ranked_primary` | Δ (removes duplicated measures) | dim_marketing_product, fact_transaction, fact_ga4_* |
| D15 | GA4 product keys not in `dim_marketing_product` | One `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` (source product / material → product hash) feeds `dim_marketing_product`, `fact_transaction` and GA4 facts. The GA4 style fallback always uses the filtered match (`material_id LIKE '%' || style_id || '%'`). `dim_marketing_product` includes **all** GA4 items not in CDP (not only `is_missing_in_cdp`) | Δ (GA4 keys now resolve) | dim_marketing_product, fact_ga4_* |

## Promo, Channel & Junk Dimensions

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D16 | NULL `MESSAGEID` / missing promo | `dim_promo` gets unknown member `ID = 0`; NULL message IDs excluded; both facts use `COALESCE(DP.ID, 0)` | Δ (JCFA NULL → 0) | dim_promo, fact_transaction |
| D17 | Channel reclassification | Classification macro + seed `seed_email_campaign_initiative`; changed rules **append** new rows (existing keys stable) | None | dim_ga_channel, fact_transaction |
| D18 | Different 2021 year filters on junk dims | Junk dimensions built from all history (no date filter), so every fact key resolves | Schema (rows added) | dim_transaction_attributes / jccc / loyalty / status_type |
| D19 | Case-sensitive transaction loyalty flag | `UPPER(C_LOYALTYTIER) IN (…)` | Δ (only mixed-case values) | dim_transaction_loyalty |
| D20 | Fact status keys without a dimension | New model [dim_transaction_status_type_brand](models/dim_transaction_status_type_brand.md) covering JCFA `"Hash Key - Status Type"` and MW `"HASHKEY_StatusType MW"` (the table the MW procedure's return message names) | Schema (new table) | new |
| D21 | ZIP format / ZIP→DMA uniqueness | ZIP normalized to `LEFT(zip, 5)` in staging for addresses, stores and seed; seed must be unique on ZIP | Δ (ZIP+4 now matches). **Test** V4 | dim_transaction_geography, fact_transaction |
| D22 | Payment method IDs shared across CDPs | Keep current dedupe; add a test that `paymentmethodid` maps to one description across CDPs | None. **Test** V3 | dim_transaction_payment_method |

## Customer

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D23 | Customer uniqueness | Enforce 1 row per master customer: sign-up picks the online-enrollment row first, then latest sign-up date; demographics pick the row with most populated attributes | Δ (duplicate rows removed) | dim_customer, fact_transaction |
| D24 | Unused `AGG_AND_BRAND` in MW customer | Dropped (no output columns use it) | None | dim_customer__mw |
| D25 | Bot thresholds / channel labels / email lists | Keep 0.8 (JCFA) and 0.9 (MW) as vars; MW channel labels unchanged; welcome email names → seed (duplicates removed) | None | dim_customer, fact_transaction |
| D26 | Demographic PII | Columns tagged `meta: {pii: true}`; masking policy applied via post-hook | None | dim_customer |

## Loyalty

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D27 | Weekly tier change detection, duplicates, idempotency | Tier model rebuilt as a `table` every run (no TEMP copies). `ROW_NUMBER()` tie-break; rows with NULL `mastercustomerid` excluded. Weekly history `int_loyalty_snapshots__filtered_to_week_end` stays incremental (seeded from `rpt.prd_*_customers_snapshot`), filtered on `date > MAX(date)` | Δ (duplicates removed). **Test** V5 | fact_customer_weekly_loyalty_tier |
| D28 | Hardcoded FY2026 / snapshot dates; week −1 at year start | All window values derived from `dim_marketing_date`: last completed week, its fiscal year/week, and each fiscal year's final week-end. Year tier = tier at the year's final week end (current year: last completed week). LY tier = same fiscal week last year. Previous week uses `"Fiscal Week Sequence Number" − 1` | Δ (week 1 LW tier; correct after FY2026) | fact_transaction_loyalty_tier |
| D29 | `Customer - Snapshot_Loyalty_Tier` invalid SQL | Define `"LW Loyalty Tier"` = prior-week tier name and `"LW Loyalty Sub Tier"` = its sub tier (Icon+ → Icon) from `fact_transaction_loyalty_tier`; unexpected MW values code 9 (not 5, which is Star). Existing sort numbers kept | Schema (fixed). Δ (unknown codes only) | dim_loyalty_tier_snapshot |
| D30 | Coupons read `rpt.customer[_jc]_snapshot_tier` | `ref('fact_customer_weekly_loyalty_tier__{jc,mw}')` (`loyalty_id`, `loyalty_tier`, `fiscalyear`, `fiscalweek`) | **Test** V7 | fact_coupon_usage |

## Transaction

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D31 | Promo allocation uses wrong columns | Each measure divided by its own column: `OTHERREVENUE`, `DISCOUNT`, `C_LOYALTYPOINTSREDEEMED`, `C_LOYALTYPOINTSEARNED`, `SHIPPINGREVENUE` | Δ | fact_transaction |
| D32 | `"Promo …"` measures repeat the line value per message | Kept as **semi-additive** (do not sum across `"Promo Id"`); documented in column descriptions | None | fact_transaction |
| D33 | MW channel cutover compares transaction ID | Macro receives the transaction date key | Δ (MW) | fact_transaction__mw |
| D34 | JCFA vs MW inconsistencies | Aligned: FY ≥ var `marketing_fact_start_fiscal_year` for promos and facts; exclude today's partial day; `UNION ALL` of parts; customer-only rows use `"Promo Id"` 0 / `"Channel Key"` 0; customer attributes **left** joined | Δ | fact_transaction |
| D35 | Non-deterministic GA4 session match | `ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY session_date, session_key)` | Δ (stable) | fact_transaction__jc |

## Coupons

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D36 | MW legacy rewards without brand filter | `T_LOY_TRANS_REWARDS.BRAND = 'MW'` for Madewell | Δ (MW) | fact_coupon_usage__mw |
| D37 | MW demand transactions inner-joined | Left joins to customer and organization, as Passport | Δ (MW) | fact_coupon_usage__mw |
| D38 | `NOT IN` against CTEs | Anti-joins (`NOT EXISTS`) | None | fact_coupon_usage |
| D39 | Offer/POS code pairing by index | Kept; test that offer and POS code lists have equal element counts | None. **Test** | fact_coupon_usage |

## GA4

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D40 | Delete/insert window mismatch | **Refined by D61 (fixed window).** Window = `[MIN(event_date) − 1, MAX(event_date)]` of GA4 events with `updated_at` > last loaded watermark (stored in `{{ this }}`). Both select and replace are bounded; `delete+insert` on date key | Δ (duplicates removed) | fact_ga4_* |
| D41 | GA4 calendar | `dim_marketing_date` (D02) | None | fact_ga4_* |
| D42 | Geo key without separators | `ABS(HASH(geo_city, geo_metro, geo_region, geo_country, geo_continent))` (multi-argument); one-time full refresh of GA4 facts and `fact_transaction__jc` at cut-over | Δ (key values change everywhere at once) | dim_ga4_geography, fact_ga4_*, fact_transaction__jc |
| D43 | NULL vs `''` duplicates in GA4 dims | Dimension columns select `COALESCE(col, '')`-equivalent values (NULL kept as display `'(not set)'`) so one row per key | Δ (labels for NULL) | dim_ga4_* |
| D44 | Sessions missing from `FACT_SESSION_JC` not counted | Count `ds.session_key` | Δ | fact_ga4_marketing_channel_daily |
| D45 | Zero placeholder measures | Kept as 0 for BI compatibility, marked deprecated; populating needs a session-to-transaction attribution rule (enhancement) | None | fact_ga4_* |
| D46 | Item performance style fallback / unused join | Product key from `int_product_attributes_jc__unioned` / `int_product_attributes_mw__hashed` (D15); unused join removed | Δ (keys align) | fact_ga4_item_performance_daily |
| D47 | Dead CTEs, `UNION` vs `UNION ALL` | Removed; `UNION ALL` before final aggregation | None | fact_ga4_view_cart, fact_ga4_item_performance_daily |

---

## Independent Refresh (Madewell, Passport, GA4)

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D48 | Madewell, Passport (JCFA) and GA4 sources refresh independently | Three independent pipelines (dbt Cloud jobs), plus a small Shared job (`dim_marketing_date`, seeds). Brand-level marts are **tables** in pipeline schemas (`MARKETING_MW`, `MARKETING_JC`; GA4 in `MARKETING`). The public mart layer in `MARKETING` is **views** that `UNION ALL` the brand tables (junk dims: `SELECT DISTINCT`). A brand refresh shows up in the views immediately, with no cross-brand rebuild. Heavy marts are **not** views: that would re-run item-level joins and hashing on every BI query | Schema (new view layer, pipeline schemas); values unchanged | All brand-pair and cross-brand marts |
| D49 | Shared persisted-key tables written by more than one pipeline | `dim_master_customer_key`, `dim_organization`, `dim_promo`, `dim_ga_channel` stay **single tables**. Each pipeline runs them with `--vars '{refresh_scope: mw\|jc}'`, so only that brand's source rows are scanned, and **merges** on the natural key. New IDs come from Snowflake **sequences** (`seq_<table>`, started at legacy `MAX(id) + 1` at cut-over), which are concurrency-safe. IDs may have gaps; uniqueness is what BI relies on | Key values for new rows only (gaps possible) | 4 key tables |
| D50 | `int_product_attributes__unioned` reads JCFA, GA4 and MW | Split by pipeline: `int_product_attributes_jc__unioned` (CDP_JC products + GA4 items, used by Passport and GA4) and `int_product_attributes_mw__hashed` (CDP products, used by Madewell). `dim_marketing_product` becomes a view over `dim_marketing_product__jc` + `dim_marketing_product__mw` | None | dim_marketing_product, fact_transaction, fact_ga4_* |
| D51 | Brands may be at different refresh points in the combined views | Every brand table carries `brand_source` and `_dbt_loaded_at` (`run_started_at`). View `marketing_refresh_status` shows the last load per pipeline, so BI can display "data as of" per brand | Schema (2 columns, 1 view) | All brand tables |

---

## Alignment with the dbt-main Repository

The migration is built inside the existing `dbt-main` project (`jcrew`). These decisions align the design with what that repository already contains and enforces.

| ID | Question | Decision | Impact | Models |
|---|---|---|---|---|
| D52 | Where do the marketing models live? (**folder part superseded by D62**) | New domain folders following the existing `cdp` / `martech` pattern: `models/intermediate/marketing/{jcrew,madewell,ga4,shared}`, `models/marts/marketing/{jcrew,madewell,ga4,shared,reporting}`, `models/audits/marketing`, `seeds/marketing`. New dbt group `Marketing` in `models/groups.yml` (**owner to be named**) | Schema | All |
| D53 | Calendar source | `dim_marketing_date` is a thin model over the existing **`dim_date_expanded`** (`models/bi/marts/datetime`, already audited against `EDWPRD.DATA.DIM_DATE_EXP`): fiscal attributes, `ly_shft_date_key`, `ly_date_key`, plus the marketing `completed_week_flag` and `fiscal_week_sequence_number`. The `EDW_MARKETING_PRD.ANALYTICS."Dim Date"`, `EDWPRD.RPT."Date Exp"` and the three TIMESUMMARY copies are not declared as sources. Refines D02 | None (V1 compares legacy RPT.DATE to the new model) | dim_marketing_date, all facts |
| D54 | **Superseded by D63.** CDP 1.0 (`CDP.PUBLIC`, `CDP_JC.PUBLIC`) or CDP 2.0 (`CDP_PROD.RAW` + in-house IRE)? | **Phase 1 uses CDP 1.0** through the existing `cdp_original` sources, because the legacy procedures, the BI history and the persisted `master_customer_key` all depend on CDP 1.0 `mastercustomerid` values. Re-platforming to CDP 2.0 (`{brand}_cdp_master_customer`) is a separate future ADR, because it changes the customer key | None | All CDP-based models |
| D55 | Reuse existing staging | Reuse what exists and extend it; add only what is missing, following the repo's patterns (section 3 of [architecture](architecture.md)). Existing column names (e.g. `master_customer_id`, `store_number`, `loyalty_tier`) are adopted in the gold models | Schema (column names) | Staging |
| D56 | GA4 | `ref()` the existing GA4 marts in `models/edw/marts/ga4` (`dim_session_jc`, `dim_item_jc`, `fact_event_jc`, `fact_item_event_jc`, `fact_session_jc`, `fact_item_transaction_jc`, `item_performance_jc`). No GA4 source or staging is added. The marketing GA4 job runs after the existing GA4 build. J.Crew only, as today | None | GA4 models |
| D57 | Naming | Repo conventions: `fact_*` (not `fct_*`); brand suffix `__jc` / `__mw` (the J.Crew CDP covers J.Crew and Factory); brand folders `jcrew` / `madewell`; one `_<model>.yml` per model with `data_tests`; uppercase SQL keywords; `is_*` booleans. Project-wide name collisions are resolved with a `marketing` qualifier: `dim_product` → `dim_marketing_product`, `dim_date` → `dim_marketing_date` | Schema (names) | All |
| D58 | Legacy-named consumption views | `generate_database_name` prefixes every custom database with the target name, so a model cannot write to `EDW_MARKETING_PRD.RPT`. Legacy-named views go in `models/marts/marketing/reporting` → `PROD_DATASTORE.MARKETING_RPT`, following the existing `models/bi/marts/reporting` precedent (views with quoted business names, e.g. `location`). At cut-over, BI changes only the database/schema of each connection; table and column names stay identical. Changing the shared macro was rejected (repo-wide blast radius) | Consumption location | Compatibility views |
| D59 | Control reports | Repo pattern: `ctrl_<legacy_table>` using `audit_helper.compare_queries` (legacy query in `old_*`, new in `new_*`) with the `_ctrl_*.yml` tests used by `ctrl_store`, plus optional disabled `diag_ctrl_*` companions. `models/audits/marketing` is added to `exclude_paths_from_project` | None | Audits |
| D61 | GA4 reload window in dbt-main | The repo documents GA4 data landing ~2 days after the event and updating for 3 more days (`_src_ga4.yml`). Marketing GA4 facts reprocess the last `var('ga4_reload_days', 5)` days on every run (`delete+insert` on the date key) instead of the `updated_at` watermark in D40, which relied on a column the upstream marts do not guarantee. Refines D40; the bounded window (no duplicate dates) still applies | None | fact_ga4_* |
| D62 | Folder structure (**superseded by D65**) | **Supersedes the folder part of D52.** A self-contained domain folder `models/marketing/` with the same shape as `models/edw` and `models/bi`: `staging/` (only for sources no other domain owns), `intermediate/{shared,jcrew,madewell,ga4}`, `marts/{shared,jcrew,madewell,ga4,reporting}`, `audits/`. Configured as `models: jcrew: marketing:` in `dbt_project.yml`, with group `Marketing` | Schema (paths) | All |
| D63 | Reuse the existing CDP staging (`models/staging/cdp/{jcrew,madewell}`) | **Supersedes D54.** The marketing models are built on the existing CDP 2.0 staging (`stg_cdp__{jc,fa,mw}_*`, from `CDP_PROD.RAW`) for both brands, not on new CDP 1.0 staging. Missing tables of sources owned by other folders are added **in those folders** (one staging folder per source). New intermediate models `int_transactions_{jc,mw}__enriched` and `int_customers_{jc,mw}__enriched` rebuild the CDP 1.0 summary attributes the legacy logic needs (gap list in [architecture §3.2](architecture.md)) | **Δ: customer key values change** (see D64); measures to be reconciled by transaction | All CDP-based models |
| D64 | Master customer under CDP 2.0 | `master_customer_id` comes from the repo's identity resolution (`jcrew_cdp_master_customer` / `madewell_cdp_master_customer`: `customer_id` → `master_customer_id`). These values differ from CDP 1.0 `mastercustomerid`, so: (1) `dim_master_customer_key` is re-seeded on the new IDs. Legacy integer keys are kept where a legacy `mastercustomerid` maps 1:1 to a new master through shared `customer_id`s, and new keys come from the sequence otherwise. (2) Control reports reconcile transaction measures by `transaction_id`, and customer counts as a ratio with tolerance instead of key-by-key. (3) Customer-level BI history (e.g. new vs repeat counts) will shift and must be signed off by the business | **Δ (customer counts and keys)** | dim_master_customer_key, dim_customer, facts, audits |
| D65 | Folder structure under `edw` | **Supersedes D62.** Marketing follows the ADR-0004 (wholesale) pattern inside the EDW domain: `models/edw/staging/marketing/<source>` (marketing-only sources, e.g. `salesforce`), `models/edw/intermediate/marketing/{shared,jcrew,madewell,ga4}` → `PROD_INTERMEDIATE.MARKETING`, `models/edw/marts/marketing/{shared,jcrew,madewell,ga4,reporting}` → `PROD_DATASTORE.MARKETING*`, control reports in `models/edw/audits/marketing` → `PROD_DATASTORE.AUDITS`. Inherits the `edw` tag and the `Data_Engineering` group, so the separate `Marketing` group is dropped (no redundant `+group`, PR standard I). Tables of sources already staged elsewhere (CDP 2.0, loyalty, JCCC, data_science) stay in their existing staging folders | Schema (paths, intermediate database) | All |
| D60 | Decision records | Decisions in this log that change business logic or set a modeling pattern are filed as ADRs in `docs/decisions/` (from `0008`), using the repo template, and referenced with `meta.decision_records` on the model or column where the logic lives. The mapping is in [architecture §12](architecture.md) | None | Docs |

---

## Build-time Validations

These assumptions cannot be verified from the SQL alone. Each is implemented as a DBT test (severity `error` unless noted) and checked in the parallel run.

| ID | Assumption | Test | If it fails |
|---|---|---|---|
| V1 | The three `TIMESUMMARY` copies match `"Dim Date"` on fiscal attributes | Singular test comparing year/week/month per date | Keep brand-specific calendar for that model |
| V2 | Raw JCCC flag domain | `accepted_values` on `C_PLCCFLAG` / `C_COBRANDFLAG` (warn) | Adjust normalization in D07 |
| V3 | Payment method ID → one description across CDPs | Singular test (warn) | Add `brand` to the payment dimension key |
| V4 | `zip_dma_cell` unique on ZIP | `unique` on seed | Choose DMA by largest coverage |
| V5 | Loyalty snapshot source retains full history | Compare distinct `snapshot_date`s vs `rpt.prd_*` | If yes, history model may become a `table` |
| V6 | Coupon `"Organization Id"` values exist in `dim_organization."Id"` | `relationships` | Revisit D11 |
| V7 | `rpt.customer[_jc]_snapshot_tier` = `rpt.mastercustomer[_jc]_snapshot_tier` | One-off `EXCEPT` comparison in parallel run | Add the legacy table as a source |
| V8 | Store IDs unique per (`"Id"`, `"Brand Name"`) | `unique_combination_of_columns` | — (key already includes brand) |
| V9 | The loyalty delete/merge feeds staged from `CDP_PROD.RAW` (`stg_cdp__{jc,mw}_loyalty_delete`, `_customer_loyalty_merge`) contain the same IDs as `LOYALTY.*_PRD.PRD_*_DELETE` / `_MERGE`, which the legacy procedures read | One-off `EXCEPT` comparison in the parallel run | Declare the loyalty-schema tables as sources instead of reusing the CDP-raw staging |
| V10 | `dim_date_expanded` matches legacy `EDW_MARKETING_PRD.ANALYTICS."Dim Date"` on fiscal year / week / month and LY keys | Control report `ctrl_date` | Add the missing attributes to `dim_marketing_date` |
