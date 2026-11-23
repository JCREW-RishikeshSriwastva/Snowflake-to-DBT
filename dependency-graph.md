# Dependency graph

This is a current-state, evidence-scoped graph of the supplied `Model.bim` and `Reports.xlsx`, not a proposed dbt dependency graph. The workbook was read as structured Excel with **no header (`header=None`)**: all **112 rows**, including the first row, are data. It lists **10 reports** and **33 distinct BIM table names**. Each report diagram retains every listed table as a separate node and adds the user-confirmed **Transaction** and **Transaction MW** dependencies through **All Measures**.

See [report lineage](report-lineage.md), [current architecture](current-architecture.md), [typed graph edges](dependency-evidence/graph_edges.csv), [model relationships](dependency-evidence/model_relationships.csv), and [model table sources](dependency-evidence/model_table_sources.csv). The [Snowflake evidence](snowflake-evidence/middle-layer-findings.md) contains the fuller live-edge graph; that companion and current architecture are maintained separately.

## Legend and reading rules

| Mark | Meaning | What it does not establish |
|---|---|---|
| Solid arrow `-->`, labeled with evidence | Physical dataflow: a source read, procedure write, BIM partition read, or explicitly labeled DAX dependency. Arrows run from dependency toward consumer. | A join, row-level coverage, refresh order, or report visual usage. |
| Dotted arrow `-.->` labeled `Workbook usage` | The workbook lists this BIM table for this report. | Which columns or measures a visual uses. |
| Thick arrow `==>` labeled `User-confirmed dependency` | User assertion that every report depends on both fact tables through All Measures. | All 737 measures executing, or a particular measure/visual binding. |
| Relationship filters (not drawn) | TOM relationship endpoints, raw `isActive` presence/value, and filter metadata retained in the relationship CSV; effective runtime filtering is not verified. | Additional report usage or physical-source lineage. |
| Blue / green nodes | Physical object / partition-backed BIM table. | Identical names do not imply identity or lineage. |
| Gray nodes | Static/local M table; no physical source found in that partition. | No model role: these tables may still provide report selectors or filtering. |
| Gold nodes | DAX-calculated table. | An independently loaded physical source. |
| Purple nodes | All Measures, the DAX measure layer hosted on a local M table. | A physical fact table or per-report measure inventory. |
| Teal / orange nodes | Procedure / report. | Live execution or report refresh was not tested here. |

The model contains **85 tables, 87 partitions, and 737 measures**, all 737 hosted on All Measures. **221 model relationships (155 omit `isActive`; 66 explicitly set `isActive: false`)** are preserved in [model_relationships.csv](dependency-evidence/model_relationships.csv); drawing those 221 links would obscure, rather than prove, report usage. The typed evidence graph uses dependency-oriented relations such as consumer `reads_physical_source` source; these diagrams intentionally reverse those read edges to display source-to-consumer dataflow. They do not expand all relationships or measure references into every report. Omitted relationship flags are not verified runtime activation or effective filtering. Transaction omits partition `mode`; its effective storage mode is unknown here. Partition-backed labels describe source mappings, not a verified import mode.

## Overview: selected upstream paths to reports

The overview shows the universal fact paths and the confirmed calendar branch, not every upstream object or every workbook table. The report-specific diagrams below provide full workbook-table coverage. Two-part RPT identifiers in the local procedures are shown under their procedure database, `EDW_MARKETING_PRD`; BIM database resolution uses the model's `Database` parameter value, also `EDW_MARKETING_PRD`.

```mermaid
flowchart LR
  upstream_jc["CDP_JC.PUBLIC.<br/>TRANSACTIONSUMMARY<br/>Selected upstream input"]:::physical
  upstream_ga["PROD_DATASTORE.GA4.<br/>DIM_SESSION_JC<br/>Selected upstream input"]:::physical
  upstream_mw["LOYALTY.MW_PRD.<br/>PRD_MW_EVENTS<br/>Selected upstream input"]:::physical
  proc_jc["EDW_MARKETING_PRD.XFRM.<br/>USP_POPULATE_TRANSACTIONSUMMARY_ADHOC"]:::procedure
  proc_mw["EDW_MARKETING_PRD.XFRM.<br/>USP_POPULATE_ADHOC_TRANSACTION_MW"]:::procedure
  rpt_jc["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction#quot;"]:::physical
  rpt_mw["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
  rpt_date["EDW_MARKETING_PRD.RPT.DATE"]:::physical
  date_exp["EDWPRD.RPT.#quot;Date Exp#quot;"]:::physical
  proc_date["EDW_MARKETING_PRD.XFRM.<br/>USP_POPULATE_ADHOC_DATE<br/>Live PROCESS; local definition missing"]:::procedure
  adhoc_date["EDW_MARKETING_PRD.RPT.ADHOC_DATE"]:::physical
  l2y["EDW_MARKETING_PRD.ANALYTICS.<br/>VW_ADHOC_TRANS_L2Y<br/>Fiscal Year >= FY2025"]:::physical
  lly["EDW_MARKETING_PRD.ANALYTICS.<br/>VW_ADHOC_TRANS_LLY<br/>FY2024 UNION NULL Transaction Date"]:::physical
  model_transaction["BIM: Transaction<br/>Two partition-backed partitions"]:::model
  model_mw["BIM: Transaction MW<br/>Partition-backed partition"]:::model
  model_date["BIM: Date<br/>Partition-backed partition"]:::model
  measure_layer["BIM: All Measures<br/>737 DAX measure definitions<br/>Local M host; report subset unknown"]:::measures
  upstream_jc -->|"Local SQL reads - E1"| proc_jc
  upstream_ga -->|"Local SQL reads - E1"| proc_jc
  upstream_mw -->|"Local SQL reads - E2"| proc_mw
  proc_jc -->|"Local SQL writes - E1"| rpt_jc
  proc_mw -->|"Local SQL writes - E2"| rpt_mw
  rpt_date -->|"Live lineage - E3"| proc_date
  date_exp -->|"Live lineage - E3"| proc_date
  proc_date -->|"Live PROCESS - E3"| adhoc_date
  rpt_jc -->|"Live DDL and lineage - E3"| l2y
  adhoc_date -->|"Live DDL and lineage - E3"| l2y
  rpt_jc -->|"Live DDL and lineage - E3"| lly
  adhoc_date -->|"Live DDL and lineage - E3"| lly
  l2y -->|"BIM partition read"| model_transaction
  lly -->|"BIM partition read"| model_transaction
  rpt_mw -->|"BIM partition read"| model_mw
  adhoc_date -->|"BIM partition read"| model_date
  model_transaction ==>|"User-confirmed dependency"| measure_layer
  model_mw ==>|"User-confirmed dependency"| measure_layer
  report_7ae25e2898["Acquisition #38; Retention<br/>Drivers"]:::report
  measure_layer -.->|"Workbook usage"| report_7ae25e2898
  report_c4fed76d16["Coupon Status and Usage Report"]:::report
  measure_layer -.->|"Workbook usage"| report_c4fed76d16
  report_d308e9ae7f["Full Price Customer"]:::report
  measure_layer -.->|"Workbook usage"| report_d308e9ae7f
  report_d30ebcce66["GA Channel Reporting"]:::report
  measure_layer -.->|"Workbook usage"| report_d30ebcce66
  report_632bfce3ab["Loyalty Customer By Tier"]:::report
  measure_layer -.->|"Workbook usage"| report_632bfce3ab
  report_b18c95b097["Promo Code Usage"]:::report
  measure_layer -.->|"Workbook usage"| report_b18c95b097
  report_66022c24b7["Promotion Engagement"]:::report
  measure_layer -.->|"Workbook usage"| report_66022c24b7
  report_273a480cfa["Rewards Analysis"]:::report
  measure_layer -.->|"Workbook usage"| report_273a480cfa
  report_daafb34657["Store Insights"]:::report
  measure_layer -.->|"Workbook usage"| report_daafb34657
  report_7d2e1cabc0["Weekly Customer By Marketing<br/>Channel"]:::report
  measure_layer -.->|"Workbook usage"| report_7d2e1cabc0
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### Overview evidence and boundaries

- **E1 - local SQL:** [`Adhoc_Transaction.sql`](../Stored%20Procedures/Adhoc_Transaction.sql), procedure declaration line 1, target line 7, `PROD_DATASTORE.GA4.DIM_SESSION_JC` read line 49, and `CDP_JC.PUBLIC.TRANSACTIONSUMMARY` read line 82. These are selected exact reads, not a complete procedure input inventory.
- **E2 - local SQL:** [`Adhoc_Transaction_MW.sql`](../Stored%20Procedures/Adhoc_Transaction_MW.sql), declaration line 1, target line 7, and `LOYALTY.MW_PRD.PRD_MW_EVENTS` read line 22. Other inputs are deliberately omitted, not asserted absent.
- **E3 - captured live evidence:** both transaction views read `RPT."Adhoc_Transaction"` and `RPT.ADHOC_DATE`. GET_DDL query IDs are `01c8296f-0624-d6be-0027-20036fb0d612` (L2Y) and `01c8296f-0624-dec4-0027-20036fb0b7ee` (LLY). ADHOC_DATE lineage query `01c8296d-0624-def0-0027-20036fb0a99a` records `RPT.DATE` and `EDWPRD.RPT."Date Exp"` ancestry through `XFRM.USP_POPULATE_ADHOC_DATE`, whose local definition is absent. Procedure hops summarize population provenance from PROCESS rather than literal procedure nodes returned by GET_LINEAGE. See [live findings](snowflake-evidence/middle-layer-findings.md) and [captured view definitions](snowflake-evidence/view_definitions.json).
- The two direct view sources have independently captured DDL: L2Y joins ADHOC_DATE with `"Fiscal Year" >= 'FY2025'`; LLY joins it with `"Fiscal Year" = 'FY2024'` and unions rows from `RPT."Adhoc_Transaction"` whose `"Transaction Date" IS NULL`. These are hard-coded captured boundaries, not inferred rolling periods. The local `USP_POPULATE_DATE` is not substituted for the missing `USP_POPULATE_ADHOC_DATE`.
- No edge is inferred between `RPT."Product"` and `RPT."Adhoc Product"`, between similarly named status-type objects, or between local selector tables and similarly named warehouse loyalty facts. Only exact mapped sources appear below.
- Solid arrows identify local SQL, BIM partition reads, captured live DDL, or captured lineage/PROCESS evidence in their labels. This revision reads the completed live artifacts locally; it makes no database or network calls and does not verify refresh execution.

## Captured live coverage and middle layers

The completed [live findings](snowflake-evidence/middle-layer-findings.md) cover **40 BIM physical anchors**, including **16 core report anchors**. The 45 depth-5 GET_LINEAGE calls (40 anchors plus five exact local-target comparisons) retain **1,119 edge observations**, with intentional cross-anchor repeats, not 1,119 globally unique edges. **Nine view DDLs** were captured. **Four optional anchors were blocked**: `RPT."Transaction MW LLY"`, `RPT."Transaction MW NRF"`, `RPT."Transaction NRF"`, and `TEMP."Transaction Prev"`; missing objects versus insufficient access could not be distinguished. All 16 core anchors were visible. This is bounded evidence, not unlimited lineage closure or proof of effective model filtering.

The compact graph below adds verified Coupon, XTD, and Date middle layers without expanding workbook report usage. Physical `EDW_MARKETING_PRD.RPT."Transaction"` and `EDW_MARKETING_PRD.RPT."Transaction MW"` are **non-Adhoc warehouse objects used by the Coupon view**, not the BIM Transaction/Transaction MW fact nodes and not aliases for their Adhoc sources. XTD reads `RPT.DATE`, **not ADHOC_DATE**, in captured DDL. Its view adds L9W and L9W Running rows. Coupon's captured DDL projects Employee Status at Transaction and FP as NULL.

```mermaid
flowchart LR
  mid_coupon_jc["EDW_MARKETING_PRD.RPT.<br/>#quot;PASSPORT COUPON STATS AND USAGE#quot;"]:::physical
  mid_coupon_mw["EDW_MARKETING_PRD.RPT.<br/>#quot;MADEWELL COUPON STATS AND USAGE#quot;"]:::physical
  mid_nonadhoc_jc["EDW_MARKETING_PRD.RPT.<br/>#quot;Transaction#quot;<br/>Physical non-Adhoc object; NOT BIM fact"]:::physical
  mid_nonadhoc_mw["EDW_MARKETING_PRD.RPT.<br/>#quot;Transaction MW#quot;<br/>Physical non-Adhoc object; NOT BIM fact"]:::physical
  mid_coupon_view["EDW_MARKETING_PRD.ANALYTICS.<br/>FACT_COUPON_TABLE"]:::physical
  mid_coupon_bim["BIM: Coupon<br/>Partition-backed"]:::model
  mid_xtd_base["EDWPRD.RPT.XTD"]:::physical
  mid_date_base["EDW_MARKETING_PRD.RPT.DATE"]:::physical
  mid_xtd_view["EDW_MARKETING_PRD.ANALYTICS.XTD"]:::physical
  mid_xtd_bim["BIM: XTD<br/>Partition-backed"]:::model
  mid_date_exp["EDWPRD.RPT.#quot;Date Exp#quot;"]:::physical
  mid_date_proc["EDW_MARKETING_PRD.XFRM.<br/>USP_POPULATE_ADHOC_DATE<br/>Live PROCESS; local definition missing"]:::procedure
  mid_adhoc_date["EDW_MARKETING_PRD.RPT.ADHOC_DATE"]:::physical
  mid_date_bim["BIM: Date<br/>Partition-backed"]:::model
  mid_coupon_jc -->|"Captured view DDL read"| mid_coupon_view
  mid_coupon_mw -->|"Captured view DDL read"| mid_coupon_view
  mid_nonadhoc_jc -->|"Captured view DDL read"| mid_coupon_view
  mid_nonadhoc_mw -->|"Captured view DDL read"| mid_coupon_view
  mid_coupon_view -->|"BIM partition read"| mid_coupon_bim
  mid_xtd_base -->|"Captured view DDL read"| mid_xtd_view
  mid_date_base -->|"Captured view DDL read"| mid_xtd_view
  mid_xtd_view -->|"BIM partition read"| mid_xtd_bim
  mid_date_base -->|"Live lineage / PROCESS"| mid_date_proc
  mid_date_exp -->|"Live lineage / PROCESS"| mid_date_proc
  mid_date_proc -->|"Observed population provenance"| mid_adhoc_date
  mid_adhoc_date -->|"BIM partition read"| mid_date_bim
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

Source: [view_definitions.json](snowflake-evidence/view_definitions.json), Coupon GET_DDL `01c8296f-0624-def0-0027-20036fb0aa72`, XTD GET_DDL `01c8296f-0624-d6be-0027-20036fb0d61e`, and the Date lineage evidence cited in E3. These middle-layer objects do not change the report diagrams' direct-partition coverage counts.

## Report coverage

Counts include All Measures as **one workbook BIM table**. Each report adds exactly two BIM nodes, Transaction and Transaction MW, for **132 report/BIM occurrences** overall (112 listed + 20 user-confirmed). Physical-source counts are distinct direct partition FQNs per report, not transitive upstream counts; the total of 75 is report/source occurrences, not 75 globally distinct objects.

| Report | Workbook BIM nodes | Added fact nodes | Total BIM nodes | Direct physical FQNs |
|---|---:|---:|---:|---:|
| Acquisition & Retention Drivers | 14 | 2 | 16 | 7 |
| Coupon Status and Usage Report | 8 | 2 | 10 | 6 |
| Full Price Customer | 14 | 2 | 16 | 6 |
| GA Channel Reporting | 13 | 2 | 15 | 8 |
| Loyalty Customer By Tier | 9 | 2 | 11 | 5 |
| Promo Code Usage | 8 | 2 | 10 | 8 |
| Promotion Engagement | 13 | 2 | 15 | 8 |
| Rewards Analysis | 8 | 2 | 10 | 6 |
| Store Insights | 10 | 2 | 12 | 6 |
| Weekly Customer By Marketing Channel | 15 | 2 | 17 | 15 |
| **Total occurrences** | **112** | **20** | **132** | **75** |

Every report-specific diagram contains all three universal fact sources: `EDW_MARKETING_PRD.ANALYTICS.VW_ADHOC_TRANS_L2Y`, `EDW_MARKETING_PRD.ANALYTICS.VW_ADHOC_TRANS_LLY`, and `EDW_MARKETING_PRD.RPT."Adhoc_Transaction_MW"`. The first two feed Transaction; the third feeds Transaction MW. All Measures is workbook-listed for every report. The thick fact-to-measure-layer arrows encode the user's confirmation, while the dotted layer-to-report arrow retains the workbook evidence.

## Exact scoped table-to-source mapping

The following inventory covers the 33 workbook tables plus the two universal fact tables. Quoted identifiers retain exact spelling, including the **two spaces** before `Adhoc` in `"Transaction - Attributes  Adhoc"`. Physical source names in diagrams are broken at the schema/object boundary for readability. Stable IDs are derived from names, not display-label punctuation.

| BIM table | Kind | Direct physical source or derivation |
|---|---|---|
| All Measures | Measure layer / local M host | 737 DAX definitions; report-specific subset unknown; no physical partition source |
| Brand | Static/local M | No physical partition source |
| Buyer Flag | Static/local M | No physical partition source |
| Coupon | Partition-backed | `"EDW_MARKETING_PRD"."ANALYTICS"."FACT_COUPON_TABLE"` |
| Custom Channel | Static/local M | No physical partition source |
| Custom Column Headers | Static/local M | No physical partition source |
| Customer | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Adhoc Customer"`<br/>`"EDW_MARKETING_PRD"."RPT"."Adhoc_Customer_MW"` |
| Customer - Snapshot Loyalty Tier (Dynamic) | Static/local M | No physical partition source |
| Date | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."ADHOC_DATE"` |
| Dim JCCC Tender | Static/local M | No physical partition source |
| Dim Loyalty | Static/local M | No physical partition source |
| Fact Loyalty Tier | Static/local M | No physical partition source |
| Filter | Static/local M | No physical partition source |
| Full Price Custom | Static/local M | No physical partition source |
| GA Channel | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Dim Channel"` |
| GA Marketing Channel (CDP) | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."GA CHANNEL"` |
| JCCC Customer Flag | Static/local M | No physical partition source |
| Measure Names | Static/local M | No physical partition source |
| NRF Shifted | Static/local M | No physical partition source |
| No Dynamic Status Flag | Static/local M | No physical partition source |
| Organization | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Organization ADHOC"` |
| Price | Static/local M | No physical partition source |
| Product | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Adhoc Product"` |
| Promo Code | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."DIM PROMO"` |
| Promo Flag | Static/local M | No physical partition source |
| Reward Flag | DAX calculated | `Transaction[Reward Flag]` and `Transaction MW[Reward Flag]` |
| Status Type | Static/local M | No physical partition source |
| Summary Store Reporting | Static/local M | No physical partition source |
| Transaction | Partition-backed | `"EDW_MARKETING_PRD"."ANALYTICS"."VW_ADHOC_TRANS_L2Y"`<br/>`"EDW_MARKETING_PRD"."ANALYTICS"."VW_ADHOC_TRANS_LLY"` |
| Transaction - Attributes | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Transaction - Attributes  Adhoc"` |
| Transaction - Loyalty | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Transaction - Loyalty Adhoc"` |
| Transaction - Status Type Brand | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Transaction - Status Type Final"` |
| Transaction Line Sub Type | Static/local M | No physical partition source |
| Transaction MW | Partition-backed | `"EDW_MARKETING_PRD"."RPT"."Adhoc_Transaction_MW"` |
| XTD | Partition-backed | `"EDW_MARKETING_PRD"."ANALYTICS"."XTD"` |

## Scoped calculated dependencies

[calculated_dependencies.csv](dependency-evidence/calculated_dependencies.csv) preserves expression references and resolution notes. Calculation dependency is not evidence that a report uses a particular calculated column.

| Calculation | Input edge(s) | Report scope here |
|---|---|---|
| DAX table `Reward Flag` | `Transaction[Reward Flag]` and `Transaction MW[Reward Flag]` -> `Reward Flag`; `UNION`, `DISTINCT`, then nonblank filtering | Drawn for **Loyalty Customer By Tier** and **Rewards Analysis**, the two reports listing this table. The final unqualified `[Reward Flag]` is filtered output/row context, not an additional physical source or invented self-loop. |
| `Organization[Channel Id]` | `Organization[Channel]` -> calculated column | Organization-listed reports: all except **Full Price Customer**. Internal column dependency retained here, not rendered as another table node. |
| `Organization[Store Opened FY]` | `Organization[Store Open Year]` -> calculated column | Same Organization scope; specific report column usage remains unknown. |
| `Organization[Exclude Closed Region]` | `Organization[Store Region]` -> calculated column | Same Organization scope; specific report column usage remains unknown. |

The model also contains calculated tables `FY-FM Bridge` (from Date), `Refresh Status` (from Transaction, Transaction MW, and Coupon), and literal DAX tables `Brand Selector` and `Transaction Brand Flag`. None is workbook-listed, so they are not added as report dependencies. Their full model inventory remains in the evidence CSVs. `Fact Loyalty Tier`, `Customer - Snapshot Loyalty Tier (Dynamic)`, `Summary Store Reporting`, and the other gray tables are **local M**, despite names suggesting warehouse facts or dynamic calculations.

## Report-specific diagrams

These diagrams stop at each table's direct BIM partition sources. The overview and Snowflake evidence cover upstream database lineage. Labels state table kind and provenance; local tables intentionally have no incoming physical-source arrow.

### 1. Acquisition & Retention Drivers

**Coverage:** 14/14 workbook table nodes + 2 user-confirmed fact nodes = **16 BIM nodes**; **7 direct physical-source nodes**.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_c8c2353948["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;XTD#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_89b7ab3e82["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc Product#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_feb91bb50d["Custom Channel<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_baf001a11a["Customer - Snapshot Loyalty<br/>Tier (Dynamic)<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_a306d071ee["Dim Loyalty<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_53684ef052["Fact Loyalty Tier<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_6645f70694["NRF Shifted<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_93c91c851e["Price<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_fb9ef89417["Product<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_ccd44b8cb7["Transaction Line Sub Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_d3980fedd7["XTD<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
  end
  report_7ae25e2898["Acquisition #38; Retention<br/>Drivers"]:::report
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_89b7ab3e82 -->|"BIM partition read"| bim_fb9ef89417
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  src_c8c2353948 -->|"BIM partition read"| bim_d3980fedd7
  bim_c8fe67f327 -.->|"Workbook usage"| report_7ae25e2898
  bim_3715179baf -.->|"Workbook usage"| report_7ae25e2898
  bim_feb91bb50d -.->|"Workbook usage"| report_7ae25e2898
  bim_baf001a11a -.->|"Workbook usage"| report_7ae25e2898
  bim_99c40ab405 -.->|"Workbook usage"| report_7ae25e2898
  bim_a306d071ee -.->|"Workbook usage"| report_7ae25e2898
  bim_53684ef052 -.->|"Workbook usage"| report_7ae25e2898
  bim_6645f70694 -.->|"Workbook usage"| report_7ae25e2898
  bim_d764d42592 -.->|"Workbook usage"| report_7ae25e2898
  bim_93c91c851e -.->|"Workbook usage"| report_7ae25e2898
  bim_fb9ef89417 -.->|"Workbook usage"| report_7ae25e2898
  bim_22a258e590 -.->|"Workbook usage"| report_7ae25e2898
  bim_ccd44b8cb7 -.->|"Workbook usage"| report_7ae25e2898
  bim_d3980fedd7 -.->|"Workbook usage"| report_7ae25e2898
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 2. Coupon Status and Usage Report

**Coverage:** 8/8 workbook table nodes + 2 user-confirmed fact nodes = **10 BIM nodes**; **6 direct physical-source nodes**.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_95f92564a8["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;FACT_COUPON_TABLE#quot;"]:::physical
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_090ed4316f["Brand<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_152428da28["Coupon<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_ccd44b8cb7["Transaction Line Sub Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
  end
  report_c4fed76d16["Coupon Status and Usage Report"]:::report
  src_95f92564a8 -->|"BIM partition read"| bim_152428da28
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  bim_c8fe67f327 -.->|"Workbook usage"| report_c4fed76d16
  bim_090ed4316f -.->|"Workbook usage"| report_c4fed76d16
  bim_3715179baf -.->|"Workbook usage"| report_c4fed76d16
  bim_152428da28 -.->|"Workbook usage"| report_c4fed76d16
  bim_99c40ab405 -.->|"Workbook usage"| report_c4fed76d16
  bim_d764d42592 -.->|"Workbook usage"| report_c4fed76d16
  bim_22a258e590 -.->|"Workbook usage"| report_c4fed76d16
  bim_ccd44b8cb7 -.->|"Workbook usage"| report_c4fed76d16
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 3. Full Price Customer

**Coverage:** 14/14 workbook table nodes + 2 user-confirmed fact nodes = **16 BIM nodes**; **6 direct physical-source nodes**.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_c8c2353948["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;XTD#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_89b7ab3e82["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc Product#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_090ed4316f["Brand<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_559420eb68["Custom Column Headers<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_baf001a11a["Customer - Snapshot Loyalty<br/>Tier (Dynamic)<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_638e249f4a["Filter<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_e365beab50["Full Price Custom<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_6645f70694["NRF Shifted<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_93c91c851e["Price<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_fb9ef89417["Product<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_ccd44b8cb7["Transaction Line Sub Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_d3980fedd7["XTD<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
  end
  report_d308e9ae7f["Full Price Customer"]:::report
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_89b7ab3e82 -->|"BIM partition read"| bim_fb9ef89417
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  src_c8c2353948 -->|"BIM partition read"| bim_d3980fedd7
  bim_c8fe67f327 -.->|"Workbook usage"| report_d308e9ae7f
  bim_090ed4316f -.->|"Workbook usage"| report_d308e9ae7f
  bim_3715179baf -.->|"Workbook usage"| report_d308e9ae7f
  bim_559420eb68 -.->|"Workbook usage"| report_d308e9ae7f
  bim_baf001a11a -.->|"Workbook usage"| report_d308e9ae7f
  bim_99c40ab405 -.->|"Workbook usage"| report_d308e9ae7f
  bim_638e249f4a -.->|"Workbook usage"| report_d308e9ae7f
  bim_e365beab50 -.->|"Workbook usage"| report_d308e9ae7f
  bim_6645f70694 -.->|"Workbook usage"| report_d308e9ae7f
  bim_93c91c851e -.->|"Workbook usage"| report_d308e9ae7f
  bim_fb9ef89417 -.->|"Workbook usage"| report_d308e9ae7f
  bim_22a258e590 -.->|"Workbook usage"| report_d308e9ae7f
  bim_ccd44b8cb7 -.->|"Workbook usage"| report_d308e9ae7f
  bim_d3980fedd7 -.->|"Workbook usage"| report_d308e9ae7f
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 4. GA Channel Reporting

**Coverage:** 13/13 workbook table nodes + 2 user-confirmed fact nodes = **15 BIM nodes**; **8 direct physical-source nodes**.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_c8c2353948["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;XTD#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_89b7ab3e82["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc Product#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_0932b1d5e2["EDW_MARKETING_PRD.RPT.<br/>#quot;GA CHANNEL#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_559420eb68["Custom Column Headers<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_baf001a11a["Customer - Snapshot Loyalty<br/>Tier (Dynamic)<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_c29c231e18["GA Marketing Channel (CDP)<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_fc64c444cc["Measure Names<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_93c91c851e["Price<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_fb9ef89417["Product<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_ccd44b8cb7["Transaction Line Sub Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_d3980fedd7["XTD<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
  end
  report_d30ebcce66["GA Channel Reporting"]:::report
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_0932b1d5e2 -->|"BIM partition read"| bim_c29c231e18
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_89b7ab3e82 -->|"BIM partition read"| bim_fb9ef89417
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  src_c8c2353948 -->|"BIM partition read"| bim_d3980fedd7
  bim_c8fe67f327 -.->|"Workbook usage"| report_d30ebcce66
  bim_3715179baf -.->|"Workbook usage"| report_d30ebcce66
  bim_559420eb68 -.->|"Workbook usage"| report_d30ebcce66
  bim_baf001a11a -.->|"Workbook usage"| report_d30ebcce66
  bim_99c40ab405 -.->|"Workbook usage"| report_d30ebcce66
  bim_c29c231e18 -.->|"Workbook usage"| report_d30ebcce66
  bim_fc64c444cc -.->|"Workbook usage"| report_d30ebcce66
  bim_d764d42592 -.->|"Workbook usage"| report_d30ebcce66
  bim_93c91c851e -.->|"Workbook usage"| report_d30ebcce66
  bim_fb9ef89417 -.->|"Workbook usage"| report_d30ebcce66
  bim_22a258e590 -.->|"Workbook usage"| report_d30ebcce66
  bim_ccd44b8cb7 -.->|"Workbook usage"| report_d30ebcce66
  bim_d3980fedd7 -.->|"Workbook usage"| report_d30ebcce66
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 5. Loyalty Customer By Tier

**Coverage:** 9/9 workbook table nodes + 2 user-confirmed fact nodes = **11 BIM nodes**; **5 direct physical-source nodes**.

**Calculated edges:** both fact Reward Flag columns feed the DAX Reward Flag table, independently of the user-confirmed measure-layer edges.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_53684ef052["Fact Loyalty Tier<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_6dd37f1057["JCCC Customer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_88beb5311b["Reward Flag<br/>DAX calculated table<br/>Workbook-listed"]:::calculated
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_ccd44b8cb7["Transaction Line Sub Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
  end
  report_632bfce3ab["Loyalty Customer By Tier"]:::report
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  bim_c8fe67f327 -.->|"Workbook usage"| report_632bfce3ab
  bim_3715179baf -.->|"Workbook usage"| report_632bfce3ab
  bim_99c40ab405 -.->|"Workbook usage"| report_632bfce3ab
  bim_53684ef052 -.->|"Workbook usage"| report_632bfce3ab
  bim_6dd37f1057 -.->|"Workbook usage"| report_632bfce3ab
  bim_d764d42592 -.->|"Workbook usage"| report_632bfce3ab
  bim_88beb5311b -.->|"Workbook usage"| report_632bfce3ab
  bim_22a258e590 -.->|"Workbook usage"| report_632bfce3ab
  bim_ccd44b8cb7 -.->|"Workbook usage"| report_632bfce3ab
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_eec26ddd9a -->|"DAX Reward Flag column"| bim_88beb5311b
  bim_c40ab1fe35 -->|"DAX Reward Flag column"| bim_88beb5311b
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 6. Promo Code Usage

**Coverage:** 8/8 workbook table nodes + 2 user-confirmed fact nodes = **10 BIM nodes**; **8 direct physical-source nodes**.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_0213a0ec7a["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc Customer#quot;"]:::physical
    src_6bb1a761b7["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Customer_MW#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_a4c6e1011e["EDW_MARKETING_PRD.RPT.<br/>#quot;DIM PROMO#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_bf3763383a["Customer<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_53684ef052["Fact Loyalty Tier<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_9fc5ebae63["Promo Code<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_86f45124f5["Promo Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
  end
  report_b18c95b097["Promo Code Usage"]:::report
  src_0213a0ec7a -->|"BIM partition read"| bim_bf3763383a
  src_6bb1a761b7 -->|"BIM partition read"| bim_bf3763383a
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_a4c6e1011e -->|"BIM partition read"| bim_9fc5ebae63
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  bim_c8fe67f327 -.->|"Workbook usage"| report_b18c95b097
  bim_3715179baf -.->|"Workbook usage"| report_b18c95b097
  bim_bf3763383a -.->|"Workbook usage"| report_b18c95b097
  bim_99c40ab405 -.->|"Workbook usage"| report_b18c95b097
  bim_53684ef052 -.->|"Workbook usage"| report_b18c95b097
  bim_d764d42592 -.->|"Workbook usage"| report_b18c95b097
  bim_9fc5ebae63 -.->|"Workbook usage"| report_b18c95b097
  bim_86f45124f5 -.->|"Workbook usage"| report_b18c95b097
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 7. Promotion Engagement

**Coverage:** 13/13 workbook table nodes + 2 user-confirmed fact nodes = **15 BIM nodes**; **8 direct physical-source nodes**.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_89b7ab3e82["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc Product#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_a4c6e1011e["EDW_MARKETING_PRD.RPT.<br/>#quot;DIM PROMO#quot;"]:::physical
    src_0932b1d5e2["EDW_MARKETING_PRD.RPT.<br/>#quot;GA CHANNEL#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_559420eb68["Custom Column Headers<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_c29c231e18["GA Marketing Channel (CDP)<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_fc64c444cc["Measure Names<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_93c91c851e["Price<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_fb9ef89417["Product<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_9fc5ebae63["Promo Code<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_86f45124f5["Promo Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_ccd44b8cb7["Transaction Line Sub Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
  end
  report_66022c24b7["Promotion Engagement"]:::report
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_0932b1d5e2 -->|"BIM partition read"| bim_c29c231e18
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_89b7ab3e82 -->|"BIM partition read"| bim_fb9ef89417
  src_a4c6e1011e -->|"BIM partition read"| bim_9fc5ebae63
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  bim_c8fe67f327 -.->|"Workbook usage"| report_66022c24b7
  bim_3715179baf -.->|"Workbook usage"| report_66022c24b7
  bim_559420eb68 -.->|"Workbook usage"| report_66022c24b7
  bim_99c40ab405 -.->|"Workbook usage"| report_66022c24b7
  bim_c29c231e18 -.->|"Workbook usage"| report_66022c24b7
  bim_fc64c444cc -.->|"Workbook usage"| report_66022c24b7
  bim_d764d42592 -.->|"Workbook usage"| report_66022c24b7
  bim_93c91c851e -.->|"Workbook usage"| report_66022c24b7
  bim_fb9ef89417 -.->|"Workbook usage"| report_66022c24b7
  bim_9fc5ebae63 -.->|"Workbook usage"| report_66022c24b7
  bim_86f45124f5 -.->|"Workbook usage"| report_66022c24b7
  bim_22a258e590 -.->|"Workbook usage"| report_66022c24b7
  bim_ccd44b8cb7 -.->|"Workbook usage"| report_66022c24b7
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 8. Rewards Analysis

**Coverage:** 8/8 workbook table nodes + 2 user-confirmed fact nodes = **10 BIM nodes**; **6 direct physical-source nodes**.

**Calculated edges:** both fact Reward Flag columns feed the DAX Reward Flag table, independently of the user-confirmed measure-layer edges.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
    src_f216c2c2ee["EDW_MARKETING_PRD.RPT.<br/>#quot;Transaction - Attributes  Adhoc#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_76f6140b1e["Dim JCCC Tender<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_53684ef052["Fact Loyalty Tier<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_88beb5311b["Reward Flag<br/>DAX calculated table<br/>Workbook-listed"]:::calculated
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_9c94f0020f["Transaction - Attributes<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
  end
  report_273a480cfa["Rewards Analysis"]:::report
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_f216c2c2ee -->|"BIM partition read"| bim_9c94f0020f
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  bim_c8fe67f327 -.->|"Workbook usage"| report_273a480cfa
  bim_3715179baf -.->|"Workbook usage"| report_273a480cfa
  bim_99c40ab405 -.->|"Workbook usage"| report_273a480cfa
  bim_76f6140b1e -.->|"Workbook usage"| report_273a480cfa
  bim_53684ef052 -.->|"Workbook usage"| report_273a480cfa
  bim_d764d42592 -.->|"Workbook usage"| report_273a480cfa
  bim_88beb5311b -.->|"Workbook usage"| report_273a480cfa
  bim_9c94f0020f -.->|"Workbook usage"| report_273a480cfa
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_eec26ddd9a -->|"DAX Reward Flag column"| bim_88beb5311b
  bim_c40ab1fe35 -->|"DAX Reward Flag column"| bim_88beb5311b
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 9. Store Insights

**Coverage:** 10/10 workbook table nodes + 2 user-confirmed fact nodes = **12 BIM nodes**; **6 direct physical-source nodes**.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_c8c2353948["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;XTD#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_3715179baf["Buyer Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_baf001a11a["Customer - Snapshot Loyalty<br/>Tier (Dynamic)<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_a306d071ee["Dim Loyalty<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_303192b9c0["Summary Store Reporting<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_ccd44b8cb7["Transaction Line Sub Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_d3980fedd7["XTD<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
  end
  report_daafb34657["Store Insights"]:::report
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  src_c8c2353948 -->|"BIM partition read"| bim_d3980fedd7
  bim_c8fe67f327 -.->|"Workbook usage"| report_daafb34657
  bim_3715179baf -.->|"Workbook usage"| report_daafb34657
  bim_baf001a11a -.->|"Workbook usage"| report_daafb34657
  bim_99c40ab405 -.->|"Workbook usage"| report_daafb34657
  bim_a306d071ee -.->|"Workbook usage"| report_daafb34657
  bim_d764d42592 -.->|"Workbook usage"| report_daafb34657
  bim_22a258e590 -.->|"Workbook usage"| report_daafb34657
  bim_303192b9c0 -.->|"Workbook usage"| report_daafb34657
  bim_ccd44b8cb7 -.->|"Workbook usage"| report_daafb34657
  bim_d3980fedd7 -.->|"Workbook usage"| report_daafb34657
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

### 10. Weekly Customer By Marketing Channel

**Coverage:** 15/15 workbook table nodes + 2 user-confirmed fact nodes = **17 BIM nodes**; **15 direct physical-source nodes**.

Organization has the three internal calculated-column dependencies listed above; report-specific use of those columns is not known.

```mermaid
flowchart LR
  subgraph physical_inputs["Direct physical sources - BIM partitions"]
    src_b2bc946f9d["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_L2Y#quot;"]:::physical
    src_0a4dc98ae4["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;VW_ADHOC_TRANS_LLY#quot;"]:::physical
    src_c8c2353948["EDW_MARKETING_PRD.ANALYTICS.<br/>#quot;XTD#quot;"]:::physical
    src_b78f3b4c50["EDW_MARKETING_PRD.RPT.<br/>#quot;ADHOC_DATE#quot;"]:::physical
    src_0213a0ec7a["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc Customer#quot;"]:::physical
    src_89b7ab3e82["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc Product#quot;"]:::physical
    src_6bb1a761b7["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Customer_MW#quot;"]:::physical
    src_6ed76e0175["EDW_MARKETING_PRD.RPT.<br/>#quot;Adhoc_Transaction_MW#quot;"]:::physical
    src_a4c6e1011e["EDW_MARKETING_PRD.RPT.<br/>#quot;DIM PROMO#quot;"]:::physical
    src_1b5bd08e88["EDW_MARKETING_PRD.RPT.<br/>#quot;Dim Channel#quot;"]:::physical
    src_0932b1d5e2["EDW_MARKETING_PRD.RPT.<br/>#quot;GA CHANNEL#quot;"]:::physical
    src_6ac5dce14f["EDW_MARKETING_PRD.RPT.<br/>#quot;Organization ADHOC#quot;"]:::physical
    src_f216c2c2ee["EDW_MARKETING_PRD.RPT.<br/>#quot;Transaction - Attributes  Adhoc#quot;"]:::physical
    src_fabfe1e88e["EDW_MARKETING_PRD.RPT.<br/>#quot;Transaction - Loyalty Adhoc#quot;"]:::physical
    src_5f2979cd96["EDW_MARKETING_PRD.RPT.<br/>#quot;Transaction - Status Type Final#quot;"]:::physical
  end
  subgraph model_tables["BIM tables - each workbook table is a separate node"]
    bim_c8fe67f327["All Measures<br/>Measure layer / local M host<br/>737 definitions; report subset unknown<br/>Workbook-listed"]:::measures
    bim_bf3763383a["Customer<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_99c40ab405["Date<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_af3d4b29e1["GA Channel<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_c29c231e18["GA Marketing Channel (CDP)<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_9369f0b0e5["No Dynamic Status Flag<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_d764d42592["Organization<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_93c91c851e["Price<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_fb9ef89417["Product<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_9fc5ebae63["Promo Code<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_22a258e590["Status Type<br/>Static / local M table<br/>Workbook-listed"]:::local
    bim_eec26ddd9a["Transaction<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_9c94f0020f["Transaction - Attributes<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_1c95575342["Transaction - Loyalty<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_81f4b9b776["Transaction - Status Type<br/>Brand<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
    bim_c40ab1fe35["Transaction MW<br/>Partition-backed BIM table<br/>User-confirmed via All Measures"]:::model
    bim_d3980fedd7["XTD<br/>Partition-backed BIM table<br/>Workbook-listed"]:::model
  end
  report_7d2e1cabc0["Weekly Customer By Marketing<br/>Channel"]:::report
  src_0213a0ec7a -->|"BIM partition read"| bim_bf3763383a
  src_6bb1a761b7 -->|"BIM partition read"| bim_bf3763383a
  src_b78f3b4c50 -->|"BIM partition read"| bim_99c40ab405
  src_1b5bd08e88 -->|"BIM partition read"| bim_af3d4b29e1
  src_0932b1d5e2 -->|"BIM partition read"| bim_c29c231e18
  src_6ac5dce14f -->|"BIM partition read"| bim_d764d42592
  src_89b7ab3e82 -->|"BIM partition read"| bim_fb9ef89417
  src_a4c6e1011e -->|"BIM partition read"| bim_9fc5ebae63
  src_b2bc946f9d -->|"BIM partition read"| bim_eec26ddd9a
  src_0a4dc98ae4 -->|"BIM partition read"| bim_eec26ddd9a
  src_f216c2c2ee -->|"BIM partition read"| bim_9c94f0020f
  src_fabfe1e88e -->|"BIM partition read"| bim_1c95575342
  src_5f2979cd96 -->|"BIM partition read"| bim_81f4b9b776
  src_6ed76e0175 -->|"BIM partition read"| bim_c40ab1fe35
  src_c8c2353948 -->|"BIM partition read"| bim_d3980fedd7
  bim_c8fe67f327 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_bf3763383a -.->|"Workbook usage"| report_7d2e1cabc0
  bim_99c40ab405 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_af3d4b29e1 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_c29c231e18 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_9369f0b0e5 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_d764d42592 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_93c91c851e -.->|"Workbook usage"| report_7d2e1cabc0
  bim_fb9ef89417 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_9fc5ebae63 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_22a258e590 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_9c94f0020f -.->|"Workbook usage"| report_7d2e1cabc0
  bim_1c95575342 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_81f4b9b776 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_d3980fedd7 -.->|"Workbook usage"| report_7d2e1cabc0
  bim_eec26ddd9a ==>|"User-confirmed dependency"| bim_c8fe67f327
  bim_c40ab1fe35 ==>|"User-confirmed dependency"| bim_c8fe67f327
  classDef physical fill:#e8f1ff,stroke:#245a91,color:#111;
  classDef model fill:#e9f5e9,stroke:#39723c,color:#111;
  classDef local fill:#f3f3f3,stroke:#666,color:#111;
  classDef calculated fill:#fff2cc,stroke:#946900,color:#111;
  classDef measures fill:#efe4ff,stroke:#744799,color:#111;
  classDef report fill:#ffe9db,stroke:#aa5721,color:#111;
  classDef procedure fill:#e2f4f4,stroke:#277575,color:#111;
```

## Validation and limits

- Parsed `Model.bim` as JSON and all 112 Excel rows without a header; reconciled all 33 listed names to BIM tables and checked scoped partition expressions against `model_table_sources.csv`.
- Counted every workbook table node and usage edge per diagram: 112/112 covered, no omitted first row, no collapsed selector tables, and exactly 20 added fact-table occurrences.
- Checked 10/10 report diagrams for both fact nodes, all three universal physical sources, All Measures, and the two labeled user-confirmed links.
- Checked direct-source mappings: 75 report/source occurrences, including both Customer partitions wherever Customer is listed. No transitive relationship/measure expansion was used to obtain those counts.
- Verified Reward Flag's DAX expression references both fact columns; drew those calculation edges only in its two workbook-listed reports. Raw relationship fields reconcile to 155 omitted `isActive` + 66 explicit `false` = 221; runtime activation/filtering is not inferred.
- Checked stable node-ID uniqueness, declared edge endpoints, quoted labels, balanced Mermaid blocks, and per-report counts. These are structural checks, **not a Mermaid renderer/browser test**.
- Physical partition references do not prove current database object existence, report visual usage, executable measure subsets, or successful refresh. The captured live branches are explicitly attributed and core object existence is documented in the live inventory; the rendered upstream graph remains intentionally selective.
