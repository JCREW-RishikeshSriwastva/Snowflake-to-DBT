# Marketing Mart - DBT Migration Design

## Project Overview

Design documentation for migrating the 23 Snowflake stored procedures in `EDW_MARKETING_PRD.XFRM` (which populate `EDW_MARKETING_PRD.RPT`) to DBT models **inside the existing `dbt-main` repository** (dbt project `jcrew`), under the EDW domain in `models/edw/{staging,intermediate,marts,audits}/marketing` (the ADR-0004 wholesale pattern). It **reuses the existing CDP staging** in `models/staging/cdp/{jcrew,madewell}`, plus the master-customer, GA4, calendar and location models ([Architecture §3](architecture.md)). The mart covers two brand groups:

- **JCFA** — J.Crew + Factory, source `CDP_JC`, loyalty program **Passport** (Green / Navy / Gold)
- **MW** — Madewell, source `CDP`, loyalty program **Insider** (Insider / Star / Icon / Icon+)

Legacy table **and column** names are preserved so existing BI reports keep working: the `alias` shown in each model design, and the quoted column names in its field tables, are rendered by a view in `models/marts/marketing/reporting` (`PROD_DATASTORE.MARKETING_RPT`). BI repoints its connection there at cut-over (D58). Gold models use snake_case columns aligned with existing dbt-main names (e.g. `master_customer_id`, `sale_revenue`) — see [Architecture §4.5, §6](architecture.md).

- [Stored Procedure Inventory](stored-procedure-inventory.md) — 23 procedures, their targets and model designs
- [Dependency Matrix](dependency-matrix.md) — sources, targets, shared tables and lineage
- [Source System Inventory](source-system-inventory.md) — all 66 source tables by system, owners / RACI, dbt coverage, monitoring and bring-into-dbt decisions
- [Report Lineage](report-lineage.md) — 14 reports × source systems and tables, inferred legacy tables, gaps, dbt exposures plan
- [Project Architecture](architecture.md) — layers, environments, project layout, naming, testing levels, control reports, code quality, orchestration (per DE-DBT Project Guide and `best_practices.md`), with deviations X1–X6 for approval
- [Decision Log](decision-log.md) — resolution of every open question (D01–D47) and build-time validations (V1–V8)
- [Shared Intermediate Logic](models/_shared_intermediate_logic.md) — staging conventions, shared `int_*` models, macros, seeds, vars

---

## Documented Models

**Changes vs legacy:** — none · **Δ** reported values change (defect fixed) · **Schema** rows/columns added · **New** new table.

### Shared / Conformed Dimensions

| Model | Target table | Procedure(s) | Changes vs legacy | Decisions |
|---|---|---|---|---|
| [dim_marketing_date](models/dim_marketing_date.md) | `RPT.DATE` | DATE | Schema | D02 |
| [dim_master_customer_key](models/dim_master_customer_key.md) | `rpt.mastercustomer_ids` | mastercustomer_ids | — | D05, D06 |
| [dim_organization](models/dim_organization.md) | `RPT."Organization ADHOC"` | Organization ADHOC | Δ | D05, D09–D12 |
| [dim_marketing_product](models/dim_marketing_product.md) | `rpt."Product"` | Product | Δ, Schema | D13–D15 |
| [dim_promo](models/dim_promo.md) | `RPT."DIM PROMO"` | DIM PROMO | Schema | D03, D05, D16 |
| [dim_ga_channel](models/dim_ga_channel.md) | `RPT."GA CHANNEL"` | GA CHANNEL | — | D03, D05, D17 |

### Transaction Junk Dimensions

| Model | Target table | Procedure(s) | Changes vs legacy | Decisions |
|---|---|---|---|---|
| [dim_transaction_attributes](models/dim_transaction_attributes.md) | `"Transaction - Attributes  Adhoc"` | Transaction - Attributes Adhoc | Schema | D18 |
| [dim_transaction_payment_method](models/dim_transaction_payment_method.md) | `"Transaction - Payment Method"` | Transaction - Attributes Adhoc | — | D22 |
| [dim_transaction_geography](models/dim_transaction_geography.md) | `"Transaction - Geography Adhoc"` | Transaction - Geography Adhoc | Δ | D03, D21 |
| [dim_transaction_jccc](models/dim_transaction_jccc.md) | `"Transaction - JCC Adhoc"` | Transaction - JCC Adhoc | Δ (possible) | D07, D18 |
| [dim_transaction_loyalty](models/dim_transaction_loyalty.md) | `"Transaction - Loyalty Adhoc"` | Transaction - Loyalty Adhoc | Δ (minor) | D18, D19 |
| [dim_transaction_status_type](models/dim_transaction_status_type.md) | `"Transaction - Status Type"` | Transaction - Status Type | Schema | D18, D20 |
| [dim_transaction_status_type_brand](models/dim_transaction_status_type_brand.md) | `"Transaction - Status_Type MW"` | *(none — key used by both transaction facts)* | New | D20 |

### Customer

| Model | Target table | Procedure(s) | Changes vs legacy | Decisions |
|---|---|---|---|---|
| [dim_customer](models/dim_customer.md) | `"Adhoc Customer"`, `"Adhoc_Customer_MW"` | Adhoc Customer, Adhoc_Customer_MW | Δ (duplicates removed) | D23–D26 |
| [dim_customer_store_preference](models/dim_customer_store_preference.md) | `"Customer - Store Preference ADHOC"`, `"… MW ADHOC"` | Adhoc Customer, Adhoc_Customer_MW | — | D06 |

### Loyalty

| Model | Target table | Procedure(s) | Changes vs legacy | Decisions |
|---|---|---|---|---|
| [fact_customer_weekly_loyalty_tier](models/fact_customer_weekly_loyalty_tier.md) | `rpt.mastercustomer_jc_snapshot_tier`, `rpt.mastercustomer_snapshot_tier` | mastercustomer_jc_snapshot_tier, mastercustomer_snapshot_mw_tier | Δ (duplicates removed) | D27 |
| [fact_transaction_loyalty_tier](models/fact_transaction_loyalty_tier.md) | `"PASSPORT LOYALTY TIER"`, `"MADEWELL LOYALTY TIER"` | PASSPORT / MADEWELL LOYALTY TIER | Δ | D02, D28 |
| [dim_loyalty_tier_snapshot](models/dim_loyalty_tier_snapshot.md) | `"Customer - Snapshot_Loyalty_Tier"` | Customer - Snapshot_Loyalty_Tier | Schema, Δ (minor) | D29 |
| [fact_coupon_usage](models/fact_coupon_usage.md) | `"PASSPORT / MADEWELL COUPON STATS AND USAGE"` | PASSPORT / MADEWELL COUPON STATS AND USAGE | Δ | D07, D08, D11, D30, D36–D39 |

### Sales

| Model | Target table | Procedure(s) | Changes vs legacy | Decisions |
|---|---|---|---|---|
| [fact_transaction](models/fact_transaction.md) | `"Adhoc_Transaction"`, `"Adhoc_Transaction_MW"` | Adhoc_Transaction, Adhoc_Transaction_MW | Δ | D14, D16, D31–D35, D42 |

### Web Analytics (GA4, JCFA)

| Model | Target table | Procedure(s) | Changes vs legacy | Decisions |
|---|---|---|---|---|
| [dim_ga4_geography](models/dim_ga4_geography.md) | `rpt."Dim Geographic"` | GA4 | Δ (key values) | D42, D43 |
| [dim_ga4_channel](models/dim_ga4_channel.md) | `rpt."Dim Channel"` | GA4 | Δ (NULL labels) | D43 |
| [dim_ga4_device](models/dim_ga4_device.md) | `rpt."Dim Device"` | GA4 | Δ (NULL labels) | D43 |
| [fact_ga4_session_item](models/fact_ga4_session_item.md) | `rpt."fact GA4"` | GA4 | Δ | D14, D15, D40–D42, D45 |
| [fact_ga4_marketing_channel_daily](models/fact_ga4_marketing_channel_daily.md) | `rpt."Fact Agg - Marketing Channel"` | GA4 | Δ | D40–D42, D44, D45 |
| [fact_ga4_item_performance_daily](models/fact_ga4_item_performance_daily.md) | `rpt."Fact Agg - Item Performance"` | GA4 | Δ | D14, D40, D45–D47 |
| [fact_ga4_view_cart](models/fact_ga4_view_cart.md) | `rpt."fact GA4 View Cart"` | GA4 | Δ | D14, D40, D42, D47 |

**Completion:** 23 / 23 procedures inventoried · 27 / 27 logical models documented (26 replacements + 1 new) · all 47 open questions resolved, plus independent-refresh (D48–D51) and dbt-main alignment (D52–D65) decisions, in the [decision log](decision-log.md) · 8 assumptions checked by build-time tests (V1–V8).

---

## High-Level Dependency Diagram

```
Sources: CDP (MW) · CDP_JC (JCFA) · LOYALTY · SALESFORCE · SFMC raw · DS demographics · GA4 · EDW
    ↓
Staging (stg_*)  →  Intermediate (int_*), macros, seeds
    ↓
┌─ Shared dims ───────────────┐   ┌─ Loyalty ─────────────────────────────┐
│ dim_marketing_date  (single calendar) │   │ int_loyalty_snapshots__filtered_to_week_end           │
│ dim_master_customer_key     │   │   ↓                                   │
│ dim_organization            │   │ fact_customer_weekly_loyalty_tier ─────┼──► fact_coupon_usage
│ dim_marketing_product, dim_promo      │   │   ↓  (+ dim_marketing_date)                     │       ▲
│ dim_ga_channel              │   │ fact_transaction_loyalty_tier          │       │ dim_organization
│ dim_transaction_* (7)       │   │   ↓                                   │
└──────────┬──────────────────┘   │ dim_loyalty_tier_snapshot             │
           │                      └──────────┬────────────────────────────┘
           ▼                                 ▼
   dim_customer (+ store preference)  ◄──  fact_transaction (JCFA, MW)
                                             │ "geo id" / "channel id" / "device id" (JCFA)
                                             ▼
┌─ Web analytics (GA4) ───────────────────────────────────────────────────┐
│ dim_ga4_geography · dim_ga4_channel · dim_ga4_device                     │
│ fact_ga4_session_item ──► fact_ga4_item_performance_daily                  │
│ fact_ga4_view_cart · fact_ga4_marketing_channel_daily                      │
└──────────────────────────────────────────────────────────────────────────┘
```

### Independent Refresh (D48–D51)

Madewell, J.Crew (Passport) and GA4 refresh independently, each with its own dbt Cloud job ([Architecture §1.1, §9.1](architecture.md)):

| dbt Cloud job | Builds | Where (`PROD_DATASTORE`) |
|---|---|---|
| Marketing – Shared | `dim_marketing_date`, `seeds/marketing` | `MARKETING`, `PROD_NORMALIZED.SEEDS_MARKETING` |
| Marketing – Madewell | `*__mw` brand tables; Madewell rows of the 4 shared key tables | `MARKETING_MW`, `MARKETING` |
| Marketing – J.Crew | `*__jc` brand tables; J.Crew/Factory rows of the 4 shared key tables | `MARKETING_JC`, `MARKETING` |
| Marketing – GA4 | `dim_ga4_*`, `fact_ga4_*` (after the existing `models/edw/marts/ga4` build) | `MARKETING` |
| Deploy (existing, on merge) | Public mart **views** and legacy-named reporting views | `MARKETING`, `MARKETING_RPT` |

Heavy marts stay **tables**. The public mart layer is **views** that only `UNION ALL` (or `SELECT DISTINCT` for junk dimensions) the brand tables. A brand refresh appears in the views immediately without rebuilding the other brand. `marketing_refresh_status` shows each pipeline's last load.

Within a pipeline, `dim_marketing_date` and the shared key tables come first, then the weekly loyalty tier → transaction loyalty tier → transaction fact, tier snapshot dim and coupon usage. `dim_customer` and the junk dimensions have no dependency on the facts. In the GA4 pipeline, `fact_ga4_item_performance_daily` runs after `fact_ga4_session_item`.

---

## Cut-over Plan

0. **Merge the PR series** into dbt-main ([Architecture §14](architecture.md)); the existing Deploy job creates staging and view layers.
1. **Seed persisted tables** (D05, D27, D49): create the key sequences at legacy `MAX(id) + 1` and clone `rpt.mastercustomer_ids`, `RPT."DIM PROMO"`, `RPT."GA CHANNEL"`, `RPT."Organization ADHOC"` and `rpt.prd_{jc,mw}_customers_snapshot` into the DBT targets.
2. **Backfill loyalty year-end weeks** missing from the weekly history (D28, `backfill_loyalty_year_end`).
3. **Load seeds**: `zip_dma_cell`, `seed_loyalty_tier`, `seed_welcome_series_emails`, `seed_email_campaign_initiative`, `seed_device_type`.
4. **Full build** with `--full-refresh` of the GA4 facts (new geo key, D42). The key tables above are protected by `full_refresh=false`.
5. **Parallel run (D01, D59)**: run the legacy procedures and DBT side by side for one weekly cycle. The `ctrl_*` control reports (`audit_helper.compare_queries`) compare each legacy table with its new model; every difference must map to a Δ decision. Run tests V1–V10.
6. **Switch BI** from `EDW_MARKETING_PRD.RPT` to `PROD_DATASTORE.MARKETING_RPT` (same relation and column names, D58), then disable the legacy procedures.
7. **Phase 2**: switch `fact_transaction` to incremental (D34 / consideration 8).

---

## Key Decisions (Summary)

| Topic | Decision |
|---|---|
| Fix vs parity | Fix defects; reconcile differences in a parallel run (D01) |
| Calendar | One `dim_marketing_date` for all models, full calendar (D02) |
| Hardcoded FY2026 / snapshot dates | Derived from `dim_marketing_date`; year tier = tier at fiscal year's final week (D28) |
| Promo allocation formulas | Each measure divided by its own column (D31) |
| `Customer - Snapshot_Loyalty_Tier` invalid SQL | Missing LW columns defined from the transaction loyalty tier model (D29) |
| Missing upstream tables | Coupons use `fact_customer_weekly_loyalty_tier` and `dim_organization` (D11, D30) |
| MW channel cutover bug | Macro receives the date key (D33) |
| Missing dimensions | New `dim_transaction_status_type_brand`; MW products added to `dim_marketing_product` (D13, D20) |
| JCCC flags / employee flag | Staging flags accept both domains; employee "as of transaction date" (D07, D08) |
| Organization column resolution | Derived values computed explicitly (D09) |
| Dev schemas | Seed for ZIP→DMA; FY2023 archives not migrated (D03) |
| Persisted keys | Cloned at cut-over, `full_refresh=false` (D05) |
| GA4 reload / geo key | Bounded reload of the last 5 days, matching GA4's late arrival; separator-safe key (D40, D61, D42) |
| Repository alignment | `models/edw/{staging,intermediate,marts,audits}/marketing` (ADR-0004 pattern, group `Data_Engineering`) |

The decisions above are proposed defaults chosen to make the design buildable. Business owners should review the Δ items in the [decision log](decision-log.md) before the parallel run.
