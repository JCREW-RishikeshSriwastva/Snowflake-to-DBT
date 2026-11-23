# Marketing Report Lineage

This document records which **reports** depend on which **source systems and tables**, and which dbt models serve each report after migration. It is based on `Report Dependency.md` (14 reports), the 23 stored procedures ([inventory](stored-procedure-inventory.md)) and the [source system inventory](source-system-inventory.md).

---

## 1. Report × Source System Matrix

Source systems S1–S12 are defined in the [source inventory](source-system-inventory.md).

**S13 — EDW reporting layer:** `EDWPRD.RPT."Date Exp"`, `XTD`, `LOCATION`, `ASSOCIATE`, `JCCC`, `POS`, `TRAFFIC`

● = the report depends on at least one table of the system.

| Report | S1 CDP 1.0 MW | S2 CDP 1.0 JC | S3 SFMC raw | S4 Loyalty JC | S5 Loyalty MW | S7 Salesforce | S8 TU demos | S9 GA4 | S11 ZIP→DMA | S13 EDW reporting | Tables |
|---|---|---|---|---|---|---|---|---|---|---|---:|
| Acquisition Report | ● | ● | ● | ● | ● | | | | | ● | 16 |
| Full Price Customer | ● | ● | | | | | | | | ● | 8 |
| Mon Biz | ● | ● | | ● | ● | | | | | ● | 13 |
| Promotion Engagement | ● | ● | | | | | | | | ● | 14 |
| Acquisition and Retention | ● | ● | | ● | ● | | | | | ● | 14 |
| GA Channel | ● | ● | | ● | ● | | | | | ● | 11 |
| Store Insights | ● | ● | | ● | ● | | | | | ● | 10 |
| Coupon Status and Usage | ● | ● | | ● | ● | | | | | ● | 12 |
| Loyalty Customer by Tier | ● | ● | | ● | ● | | | | | ● | 8 |
| Reward Analysis | ● | ● | | ● | ● | | | | | ● | 10 |
| Loyalty Transaction By Tier | ● | ● | | | | | | | | ● | 8 |
| Promo Code Usage | ● | ● | | | | | | | | ● | 10 |
| Adhoc Reporting | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | 37 |
| Store Omni Dashboard | | | | | | | | | | ● | 7 |
| **Reports per system** | 13 | 13 | 2 | 9 | 9 | 1 | 1 | 1 | 1 | 14 | |

**Key points**
- **CDP 1.0 summaries reach every marketing report.** All 13 marketing reports depend on `CUSTOMERSUMMARY` and `TRANSACTIONSUMMARY` in both CDP instances (D63, D64).
- **The EDW reporting layer reaches every report.** `EDWPRD.RPT."Date Exp"` is the reporting calendar for all 14 reports, and `EDWPRD.RPT.XTD` feeds 13 (all except Mon Biz). The BI tool joins them directly. In dbt-main, `"Date Exp"` corresponds to `dim_date_expanded`.
- **Loyalty snapshots** (`PRD_*_CUSTOMERS_SNAPSHOT`) feed 7 reports.
- **Adhoc Reporting** is the broadest report (37 tables) and the only consumer of the Salesforce, TU demographics, ZIP→DMA and GA4 dependencies.
- **Store Omni Dashboard** depends only on the EDW reporting layer.

---

## 2. Table × Report Matrix

AQ Acquisition · FPC Full Price Customer · MB Mon Biz · PE Promotion Engagement · AR Acquisition and Retention · GC GA Channel · SI Store Insights · CSU Coupon Status and Usage · LCT Loyalty Customer by Tier · RA Reward Analysis · LTT Loyalty Transaction By Tier · PCU Promo Code Usage · AH Adhoc Reporting · SO Store Omni Dashboard

| Source table | AQ | FPC | MB | PE | AR | GC | SI | CSU | LCT | RA | LTT | PCU | AH | SO |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `CDP.PUBLIC.CUSTOMERSUMMARY` | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | |
| `CDP.PUBLIC.TRANSACTIONSUMMARY` | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | |
| `CDP.PUBLIC.ORGANIZATIONSUMMARY` | ● | ● | ● | ● | ● | ● | ● | | | ● | ● | ● | ● | |
| `CDP.PUBLIC.PRODUCTSUMMARY` | | | ● | ● | ● | | | | | | | | ● | |
| `CDP.PUBLIC.PRODUCTCATEGORYSUMMARY` | | | ● | ● | ● | | | | | | | | ● | |
| `CDP.PUBLIC.TRANSACTIONITEMMESSAGEXREF` | | | | ● | | | | | | | | ● | ● | |
| `CDP.PUBLIC.MASTERCUSTOMER` | | | | | | | | | | | | | ● | |
| `CDP.PUBLIC.ADDRESS` | | | | | | | | | | | | | ● | |
| `CDP_JC.PUBLIC.CUSTOMERSUMMARY` | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | |
| `CDP_JC.PUBLIC.TRANSACTIONSUMMARY` | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | |
| `CDP_JC.PUBLIC.ORGANIZATIONSUMMARY` | ● | ● | ● | ● | ● | ● | ● | | | ● | ● | ● | ● | |
| `CDP_JC.PUBLIC.PRODUCTSUMMARY` | | | ● | ● | ● | | | | | | | | ● | |
| `CDP_JC.PUBLIC.PRODUCTCATEGORYSUMMARY` | | | ● | ● | ● | | | | | | | | ● | |
| `CDP_JC.PUBLIC.TRANSACTIONITEMMESSAGEXREF` | | | | ● | | | | | | | | ● | ● | |
| `CDP_JC.PUBLIC.MASTERCUSTOMER` | | | | | | | | | | | | | ● | |
| `CDP_JC.PUBLIC.ADDRESS` | | | | | | | | | | | | | ● | |
| `CDP_PROD.RAW.JC_SENDJOBS` / `JC_BOUNCES` | ● | | | | | | | | | | | | ● | |
| `CDP_PROD.RAW.FA_SENDJOBS` / `FA_BOUNCES` | ● | | | | | | | | | | | | ● | |
| `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS` | ● | | | | | | | | | | | | ● | |
| `LOYALTY.JC_PRD.PRD_JC_DELETE` / `PRD_JC_MERGE` | ● | | | | | | | | | | | | ● | |
| `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT` | | | ● | | ● | ● | ● | ● | ● | | | | ● | |
| `LOYALTY.JC_PRD.PRD_JC_EVENTS` | | | | | | | | ● | | | | | | |
| `LOYALTY.JC_PRD.PRD_JC_COUPONS` | | | | | | | | ● | | ● | | | | |
| `LOYALTY.JC_PRD.T_LOY_TRANS_REWARDS` | | | | | | | | ● | | | | | | |
| `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS` | ● | | | | | | | | | | | | ● | |
| `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT` | | | ● | | ● | ● | ● | ● | ● | | | | ● | |
| `LOYALTY.MW_PRD.PRD_MW_EVENTS` | | | | | | | | ● | | | | | | |
| `LOYALTY.MW_PRD.PRD_MW_COUPONS` | | | | | | | | | | ● | | | | |
| `SALESFORCE.SFC_CORE.CONTACT` | | | | | | | | | | | | | ● | |
| `DS.PUBLIC.JCFA_TU_DEMOS` | | | | | | | | | | | | | ● | |
| `DS_DEV.JOAN.ZIP_DMA_CELL` | | | | | | | | | | | | | ● | |
| `PROD_DATASTORE.GA4.DIM_ITEM_JC` / `DIM_SESSION_JC` / `FACT_SESSION_JC` / `ITEM_PERFORMANCE_JC` / `FACT_EVENT_JC` | | | | | | | | | | | | | ● | |
| `EDWPRD.RPT."Date Exp"` | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● |
| `EDWPRD.RPT.XTD` | ● | ● | | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● | ● |
| `EDWPRD.RPT.LOCATION` | | | | | | ● | | | | | | | ● | ● |
| `EDWPRD.RPT.ASSOCIATE` | | | | | | | | | | | | | | ● |
| `EDWPRD.RPT.JCCC` | | | | | | | | | | | | | | ● |
| `EDWPRD.RPT.POS` | | | | | | | | | | | | | | ● |
| `EDWPRD.RPT.TRAFFIC` | | | | | | | | | | | | | | ● |

---

## 3. Report-Level Lineage

Each marketing report traces from its source systems through the legacy RPT tables and procedures to the public dbt models that serve it. The S13 tables are joined by the report directly and are listed in the last column.

| Report | Source systems | Legacy RPT tables / procedures | Public dbt models | Direct EDW reporting tables |
|---|---|---|---|---|
| **Acquisition Report** | S1, S2, S3, S4, S5, S13 | `"Adhoc Customer"` / `"Adhoc_Customer_MW"` (#17, #18), `"Adhoc_Transaction(_MW)"` (#19, #20), `"Organization ADHOC"` (#3) | `dim_customer`, `fact_transaction`, `dim_organization` | Date Exp, XTD |
| **Full Price Customer** | S1, S2, S13 | `"Adhoc_Transaction(_MW)"`, `"Adhoc Customer(_MW)"`, `"Organization ADHOC"` | `fact_transaction`, `dim_customer`, `dim_organization` | Date Exp, XTD |
| **Mon Biz** | S1, S2, S4, S5, S13 | `"Adhoc_Transaction(_MW)"`, `"Product"` (#4), `"PASSPORT / MADEWELL LOYALTY TIER"` (#14, #15), `"Customer - Snapshot_Loyalty_Tier"` (#16) | `fact_transaction`, `dim_marketing_product`, `fact_transaction_loyalty_tier`, `dim_loyalty_tier_snapshot` | Date Exp |
| **Promotion Engagement** | S1, S2, S13 | `"DIM PROMO"` (#5), `"Adhoc_Transaction(_MW)"`, `"Product"` | `dim_promo`, `fact_transaction`, `dim_marketing_product` | Date Exp, XTD |
| **Acquisition and Retention** | S1, S2, S4, S5, S13 | `"Adhoc_Transaction(_MW)"`, `"Product"`, `"Transaction - Status Type"` (#11), loyalty tier tables (#14–#16) | `fact_transaction`, `dim_marketing_product`, `dim_transaction_status_type`, `fact_transaction_loyalty_tier`, `dim_loyalty_tier_snapshot` | Date Exp, XTD |
| **GA Channel** | S1, S2, S4, S5, S13 | `"GA CHANNEL"` (#6), `"Adhoc_Transaction(_MW)"`, loyalty tier tables | `dim_ga_channel`, `fact_transaction`, `fact_transaction_loyalty_tier` | Date Exp, XTD, LOCATION |
| **Store Insights** | S1, S2, S4, S5, S13 | `"Organization ADHOC"`, `"Adhoc_Transaction(_MW)"`, loyalty tier tables | `dim_organization`, `fact_transaction`, `fact_transaction_loyalty_tier` | Date Exp, XTD |
| **Coupon Status and Usage** | S1, S2, S4, S5, S13 | `"PASSPORT / MADEWELL COUPON STATS AND USAGE"` (#21, #22), weekly tier (#12, #13) | `fact_coupon_usage`, `fact_customer_weekly_loyalty_tier` | Date Exp, XTD |
| **Loyalty Customer by Tier** | S1, S2, S4, S5, S13 | `mastercustomer_*_snapshot_tier` (#12, #13), loyalty tier tables (#14–#16) | `fact_customer_weekly_loyalty_tier`, `fact_transaction_loyalty_tier`, `dim_loyalty_tier_snapshot` | Date Exp, XTD |
| **Reward Analysis** | S1, S2, S4, S5, S13 | Coupon tables (#21, #22), `"Transaction - Loyalty Adhoc"` (#10) | `fact_coupon_usage`, `dim_transaction_loyalty`, `fact_transaction` | Date Exp, XTD |
| **Loyalty Transaction By Tier** | S1, S2, S13 | `"Transaction - Loyalty Adhoc"` (#10), `"Adhoc_Transaction(_MW)"` | `dim_transaction_loyalty`, `fact_transaction` | Date Exp, XTD |
| **Promo Code Usage** | S1, S2, S13 | `"DIM PROMO"` (#5), `"Adhoc_Transaction(_MW)"` | `dim_promo`, `fact_transaction` | Date Exp, XTD |
| **Adhoc Reporting** | S1, S2, S3, S4, S5, S7, S8, S9, S11, S13 | Adhoc customer and transaction tables (#17–#20), store preference, junk dimensions (#7–#11), `mastercustomer_ids` (#2), `"Product"` (#4), `"DIM PROMO"`, `"GA CHANNEL"`, `"Organization ADHOC"`, GA4 tables `"fact GA4"`, `"Fact Agg - Marketing Channel"`, `"Fact Agg - Item Performance"`, `"fact GA4 View Cart"`, `"Dim Geographic"` / `"Dim Channel"` / `"Dim Device"` (#23), loyalty tier tables (#14–#16) | `dim_customer`, `dim_customer_store_preference`, `fact_transaction`, `dim_transaction_*`, `dim_master_customer_key`, `dim_marketing_product`, `dim_promo`, `dim_ga_channel`, `dim_organization`, `fact_ga4_*`, `dim_ga4_*`, `fact_transaction_loyalty_tier`, `dim_loyalty_tier_snapshot` | Date Exp, XTD, LOCATION |

Every legacy RPT table above is served under its legacy name by a view in `PROD_DATASTORE.MARKETING_RPT` (D58). The full lineage of a marketing report is: report → `MARKETING_RPT` view → public dbt model → staging → source, plus the report's direct joins to `EDWPRD.RPT."Date Exp"` / `XTD` / `LOCATION`.

---

## 4. Report Lineage in dbt (Exposures)

Each report is a dbt **exposure** that depends on the `MARKETING_RPT` views (or public models) it reads, plus the EDW reporting models. dbt docs show the full chain (report → models → staging → sources), and `dbt build --select +exposure:<report>` rebuilds exactly what a report needs.

```yaml
# models/edw/marts/marketing/reporting/_marketing_exposures.yml
exposures:
  - name: coupon_status_and_usage_report
    label: Coupon Status and Usage Report
    type: dashboard
    maturity: high
    url: <BI report URL>
    description: Loyalty coupon issuance, redemption and attributed demand (Passport and Insider).
    depends_on:
      - ref('rpt_passport_coupon_stats_and_usage')
      - ref('rpt_madewell_coupon_stats_and_usage')
      - ref('dim_date_expanded')              # EDWPRD.RPT."Date Exp"
      - ref('xtd')                            # EDWPRD.RPT.XTD
    owner:
      name: <report owner>
      email: <email>
    meta:
      source_systems: [S1, S2, S4, S5, S13]
      refresh_dependency: [J.Crew job, Madewell job]
```

The 13 marketing reports are defined with the marketing reporting views. Store Omni Dashboard is defined in the BI / EDW domain, since its tables are outside marketing.
