# Marketing dbt project

Standalone dbt project that replaces the read side of the marketing stored procedures
(`EDW_MARKETING_PRD.XFRM.USP_POPULATE_*`). **Current scope: staging (61), intermediate (33) and marts (33).**
Intermediate models are views in `int_marketing`; marts are tables (some incremental). Deviations from
legacy procedure logic are marked in SQL with `-- NOTE legacy difference:`. Not yet built or tested in Snowflake.

## Setup

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install dbt-snowflake
copy profiles.yml.example profiles.yml   # then set the DBT_SNOWFLAKE_* env vars
$env:DBT_PROFILES_DIR = (Get-Location)
dbt deps
dbt debug
dbt parse
dbt build --select tag:staging          # views + tests
dbt source freshness
```

## Conventions

- One folder per source system under `models/staging/<source>`, each with `_src_<source>.yml`.
- Models are named `stg_<source>__<entity>`, materialized as **views**, schema `stg_<source>`
  (prefixed with the developer schema outside `prod`, see `macros/generate_schema_name.sql`).
- Staging selects **only the source columns the stored procedures use**, renamed to lower snake_case.
  CDP 1.0 names are kept word-for-word (`transactiontimestamp`, `c_loyaltytier`) so they trace
  back to the procedures; quoted EDW names with spaces become snake_case (`"Date Key"` -> `date_key`).
- No business logic, joins or dedupe in staging. The loyalty snapshots (11B / 4.4B rows) are plain views.
- Tables containing customer data carry `meta: {contains_pii: true}`.
- Freshness is set only where the cadence is known (loyalty snapshots weekly 8d/10d, JCCC daily 1d/3d);
  everything else declares its `loaded_at_field` with `freshness: null` until SLAs are agreed.

## Staging inventory (61 models)

| Folder | Model | Source | Columns |
|---|---|---|---:|
| cdp_jc | `stg_cdp_jc__transactionsummary` | `CDP_JC.PUBLIC.TRANSACTIONSUMMARY` | 58 |
| cdp_jc | `stg_cdp_jc__customersummary` | `CDP_JC.PUBLIC.CUSTOMERSUMMARY` | 78 |
| cdp_jc | `stg_cdp_jc__customer` | `CDP_JC.PUBLIC.CUSTOMER` | 62 |
| cdp_jc | `stg_cdp_jc__mastercustomer` | `CDP_JC.PUBLIC.MASTERCUSTOMER` | 3 |
| cdp_jc | `stg_cdp_jc__organizationsummary` | `CDP_JC.PUBLIC.ORGANIZATIONSUMMARY` | 16 |
| cdp_jc | `stg_cdp_jc__address` | `CDP_JC.PUBLIC.ADDRESS` | 9 |
| cdp_jc | `stg_cdp_jc__productsummary` | `CDP_JC.PUBLIC.PRODUCTSUMMARY` | 24 |
| cdp_jc | `stg_cdp_jc__productcategorysummary` | `CDP_JC.PUBLIC.PRODUCTCATEGORYSUMMARY` | 9 |
| cdp_jc | `stg_cdp_jc__productcategoryxref` | `CDP_JC.PUBLIC.PRODUCTCATEGORYXREF` | 4 |
| cdp_jc | `stg_cdp_jc__transactionitemmessagexref` | `CDP_JC.PUBLIC.TRANSACTIONITEMMESSAGEXREF` | 5 |
| cdp_jc | `stg_cdp_jc__transactionpaymentmethodxref` | `CDP_JC.PUBLIC.TRANSACTIONPAYMENTMETHODXREF` | 6 |
| cdp_jc | `stg_cdp_jc__paymentmethod` | `CDP_JC.PUBLIC.PAYMENTMETHOD` | 6 |
| cdp_jc | `stg_cdp_jc__timesummary` | `CDP_JC.PUBLIC.TIMESUMMARY` | 9 |
| cdp_mw | `stg_cdp_mw__transactionsummary` | `CDP.PUBLIC.TRANSACTIONSUMMARY` | 50 |
| cdp_mw | `stg_cdp_mw__customersummary` | `CDP.PUBLIC.CUSTOMERSUMMARY` | 59 |
| cdp_mw | `stg_cdp_mw__customer` | `CDP.PUBLIC.CUSTOMER` | 43 |
| cdp_mw | `stg_cdp_mw__mastercustomer` | `CDP.PUBLIC.MASTERCUSTOMER` | 3 |
| cdp_mw | `stg_cdp_mw__organizationsummary` | `CDP.PUBLIC.ORGANIZATIONSUMMARY` | 16 |
| cdp_mw | `stg_cdp_mw__address` | `CDP.PUBLIC.ADDRESS` | 9 |
| cdp_mw | `stg_cdp_mw__productsummary` | `CDP.PUBLIC.PRODUCTSUMMARY` | 24 |
| cdp_mw | `stg_cdp_mw__productcategorysummary` | `CDP.PUBLIC.PRODUCTCATEGORYSUMMARY` | 9 |
| cdp_mw | `stg_cdp_mw__productcategoryxref` | `CDP.PUBLIC.PRODUCTCATEGORYXREF` | 4 |
| cdp_mw | `stg_cdp_mw__transactionitemmessagexref` | `CDP.PUBLIC.TRANSACTIONITEMMESSAGEXREF` | 5 |
| cdp_mw | `stg_cdp_mw__transactionpaymentmethodxref` | `CDP.PUBLIC.TRANSACTIONPAYMENTMETHODXREF` | 6 |
| cdp_mw | `stg_cdp_mw__paymentmethod` | `CDP.PUBLIC.PAYMENTMETHOD` | 6 |
| cdp_mw | `stg_cdp_mw__timesummary` | `CDP.PUBLIC.TIMESUMMARY` | 9 |
| cdp_raw | `stg_cdp_raw__jc_bounces` | `CDP_PROD.RAW.JC_BOUNCES` | 4 |
| cdp_raw | `stg_cdp_raw__jc_sendjobs` | `CDP_PROD.RAW.JC_SENDJOBS` | 5 |
| cdp_raw | `stg_cdp_raw__fa_bounces` | `CDP_PROD.RAW.FA_BOUNCES` | 4 |
| cdp_raw | `stg_cdp_raw__fa_sendjobs` | `CDP_PROD.RAW.FA_SENDJOBS` | 5 |
| cdp_raw | `stg_cdp_raw__mw_bounces` | `CDP_PROD.RAW.MW_BOUNCES` | 4 |
| cdp_raw | `stg_cdp_raw__mw_sendjobs` | `CDP_PROD.RAW.MW_SENDJOBS` | 5 |
| loyalty_jc | `stg_loyalty_jc__customers` | `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS` | 13 |
| loyalty_jc | `stg_loyalty_jc__customers_snapshot` | `LOYALTY.JC_PRD.PRD_JC_CUSTOMERS_SNAPSHOT` | 14 |
| loyalty_jc | `stg_loyalty_jc__delete` | `LOYALTY.JC_PRD.PRD_JC_DELETE` | 2 |
| loyalty_jc | `stg_loyalty_jc__merge` | `LOYALTY.JC_PRD.PRD_JC_MERGE` | 2 |
| loyalty_jc | `stg_loyalty_jc__events` | `LOYALTY.JC_PRD.PRD_JC_EVENTS` | 16 |
| loyalty_jc | `stg_loyalty_jc__coupons` | `LOYALTY.JC_PRD.PRD_JC_COUPONS` | 12 |
| loyalty_jc | `stg_loyalty_jc__trans_rewards` | `LOYALTY.JC_PRD.T_LOY_TRANS_REWARDS` | 7 |
| loyalty_mw | `stg_loyalty_mw__customers` | `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS` | 13 |
| loyalty_mw | `stg_loyalty_mw__customers_snapshot` | `LOYALTY.MW_PRD.PRD_MW_CUSTOMERS_SNAPSHOT` | 14 |
| loyalty_mw | `stg_loyalty_mw__delete` | `LOYALTY.MW_PRD.PRD_MW_DELETE` | 2 |
| loyalty_mw | `stg_loyalty_mw__merge` | `LOYALTY.MW_PRD.PRD_MW_MERGE` | 2 |
| loyalty_mw | `stg_loyalty_mw__events` | `LOYALTY.MW_PRD.PRD_MW_EVENTS` | 16 |
| loyalty_mw | `stg_loyalty_mw__coupons` | `LOYALTY.MW_PRD.PRD_MW_COUPONS` | 12 |
| jccc | `stg_jccc__identities` | `LOYALTY.JCCC_PRD.PRD_JCCC_IDENTITIES` | 4 |
| salesforce | `stg_salesforce__contact` | `SALESFORCE.SFC_CORE.CONTACT` | 12 |
| data_science | `stg_data_science__jcfa_tu_demos` | `DS.PUBLIC.JCFA_TU_DEMOS` | 5 |
| data_science | `stg_data_science__mw_tu_demos` | `DS.PUBLIC.MW_TU_DEMOS` | 5 |
| ga4 | `stg_ga4__dim_session_jc` | `PROD_DATASTORE.GA4.DIM_SESSION_JC` | 14 |
| ga4 | `stg_ga4__dim_item_jc` | `PROD_DATASTORE.GA4.DIM_ITEM_JC` | 10 |
| ga4 | `stg_ga4__fact_event_jc` | `PROD_DATASTORE.GA4.FACT_EVENT_JC` | 21 |
| ga4 | `stg_ga4__fact_item_event_jc` | `PROD_DATASTORE.GA4.FACT_ITEM_EVENT_JC` | 11 |
| ga4 | `stg_ga4__fact_session_jc` | `PROD_DATASTORE.GA4.FACT_SESSION_JC` | 20 |
| ga4 | `stg_ga4__fact_item_transaction_jc` | `PROD_DATASTORE.GA4.FACT_ITEM_TRANSACTION_JC` | 11 |
| ga4 | `stg_ga4__item_performance_jc` | `PROD_DATASTORE.GA4.ITEM_PERFORMANCE_JC` | 10 |
| edw_reference | `stg_edw_reference__rpt_dim_date_exp` | `EDWPRD.DATA.RPT_DIM_DATE_EXP` | 3 |
| edw_reference | `stg_edw_reference__date_exp` | `EDWPRD.RPT.DATE EXP` | 15 |
| edw_reference | `stg_edw_reference__location` | `EDWPRD.RPT.LOCATION` | 21 |
| edw_reference | `stg_edw_reference__timesummary` | `EDW_MARKETING_PRD.ANALYTICS.TIMESUMMARY` | 9 |
| edw_reference | `stg_edw_reference__dim_date` | `EDW_MARKETING_PRD.ANALYTICS.DIM DATE` | 24 |

Declared without a staging model: `DS_DEV.JOAN.ZIP_DMA_CELL` (personal schema, to be replaced by a seed).
