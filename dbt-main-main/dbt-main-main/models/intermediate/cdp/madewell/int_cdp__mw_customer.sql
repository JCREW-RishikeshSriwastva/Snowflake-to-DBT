{{
    config(
        materialized='table',
        unique_key='source_customer_id',
        tags=['cdp_customer','cdp'],
        snowflake_warehouse="DBT_M_WH"
    )
}}

{#-
  Same grain and dedupe pattern as int_cdp__jc_customer (JC). Compare prod metadata to the deployed
  Madewell INT_CDP customer table when validating contracts.

  UNION ALL: int_cdp__mw_customer_unified | int_cdp__mw_contact_extract_unified |
             int_cdp__mw_customer_transaction | int_cdp__mw_customer_null_transaction
  (no join between unified and contact.)

  Dedupe: PARTITION BY source_customer_id
          ORDER BY last_updated_datetime DESC NULLS LAST, customer_sorting_order DESC
  customer_sorting_order: unified=4, contact=3, txn=2, null_txn=1.

  bm_cust_nbr is carried from the unified source when present (NULL on other branches).
  rowcreated is recomputed as MIN(rowcreated) per source_customer_id across all stacked
  branches so the earliest-seen timestamp is preserved even when the deduped winner is
  not the unified source.
-#}

WITH branch_unified AS (
    SELECT
        u.source_customer_id,
        u.customer_source,
        u.customer_id,
        u.loyalty_id,
        u.uuid,
        u.first_name,
        u.middle_name,
        u.last_name,
        u.email,
        u.primary_phone,
        u.secondary_phone,
        u.mobile_phone,
        u.birth_month,
        u.birth_day,
        u.do_not_mail,
        u.always_mail,
        u.do_not_rent,
        u.ds_churn_segment,
        u.ds_clv_revenue_one_year,
        u.clv_profit_one_year,
        u.ds_discount_sensitivity_segment,
        u.ds_department_affinity_1,
        u.ds_department_affinity_2,
        u.ds_department_affinity_3,
        u.ds_class_affinity_1,
        u.ds_class_affinity_2,
        u.ds_class_affinity_3,
        u.ds_head_room,
        u.ds_persona,
        u.ds_flex_1,
        u.ds_flex_2,
        u.ds_flex_3,
        u.ds_flex_4,
        u.ds_flex_5,
        CAST(u.last_updated_datetime AS TIMESTAMP_TZ(9)) AS last_updated_datetime,
        4 AS customer_sorting_order,
        u.bm_cust_nbr,
        u.rowcreated
    FROM {{ ref('int_cdp__mw_customer_unified') }} AS u
),

branch_contact AS (
    SELECT
        s.mw_source_customer_id AS source_customer_id,
        s.customer_source,
        s.contact_id AS customer_id,
        s.loyalty_id,
        s.uuid,
        s.first_name,
        s.middle_name,
        s.last_name,
        s.email,
        s.primary_phone,
        s.secondary_phone,
        s.mobile_phone,
        s.birth_month,
        s.birth_day,
        s.do_not_mail,
        s.always_mail,
        s.do_not_rent,
        s.ds_churn_segment,
        s.ds_clv_revenue_one_year,
        s.clv_profit_one_year,
        s.ds_discount_sensitivity_segment,
        s.ds_department_affinity_1,
        s.ds_department_affinity_2,
        s.ds_department_affinity_3,
        s.ds_class_affinity_1,
        s.ds_class_affinity_2,
        s.ds_class_affinity_3,
        s.ds_head_room,
        s.ds_persona,
        s.ds_flex_1,
        s.ds_flex_2,
        s.ds_flex_3,
        s.ds_flex_4,
        s.ds_flex_5,
        CAST(s.last_updated_datetime AS TIMESTAMP_TZ(9)) AS last_updated_datetime,
        3 AS customer_sorting_order,
        s.bm_cust_nbr,
        s.rowcreated
    FROM {{ ref('int_cdp__mw_contact_extract_unified') }} AS s
),

branch_transaction AS (
    SELECT
        t.source_customer_id,
        t.customer_source,
        t.customer_id,
        t.loyalty_id,
        t.uuid,
        t.first_name,
        t.middle_name,
        t.last_name,
        t.email,
        t.primary_phone,
        t.secondary_phone,
        t.mobile_phone,
        t.birth_month,
        t.birth_day,
        t.do_not_mail,
        t.always_mail,
        t.do_not_rent,
        t.ds_churn_segment,
        t.ds_clv_revenue_one_year,
        t.clv_profit_one_year,
        t.ds_discount_sensitivity_segment,
        t.ds_department_affinity_1,
        t.ds_department_affinity_2,
        t.ds_department_affinity_3,
        t.ds_class_affinity_1,
        t.ds_class_affinity_2,
        t.ds_class_affinity_3,
        t.ds_head_room,
        t.ds_persona,
        t.ds_flex_1,
        t.ds_flex_2,
        t.ds_flex_3,
        t.ds_flex_4,
        t.ds_flex_5,
        CAST(t.last_updated_datetime AS TIMESTAMP_TZ(9)) AS last_updated_datetime,
        2 AS customer_sorting_order,
        CAST(NULL AS VARCHAR) AS bm_cust_nbr,
        CAST(t.last_updated_datetime AS TIMESTAMP_TZ(9)) AS rowcreated
    FROM {{ ref('int_cdp__mw_customer_transaction') }} AS t
),

branch_null_transaction AS (
    SELECT
        n.source_customer_id,
        n.customer_source,
        n.customer_id,
        n.loyalty_id,
        n.uuid,
        n.first_name,
        n.middle_name,
        n.last_name,
        n.email,
        n.primary_phone,
        n.secondary_phone,
        n.mobile_phone,
        n.birth_month,
        n.birth_day,
        n.do_not_mail,
        n.always_mail,
        n.do_not_rent,
        n.ds_churn_segment,
        n.ds_clv_revenue_one_year,
        n.clv_profit_one_year,
        n.ds_discount_sensitivity_segment,
        n.ds_department_affinity_1,
        n.ds_department_affinity_2,
        n.ds_department_affinity_3,
        n.ds_class_affinity_1,
        n.ds_class_affinity_2,
        n.ds_class_affinity_3,
        n.ds_head_room,
        n.ds_persona,
        n.ds_flex_1,
        n.ds_flex_2,
        n.ds_flex_3,
        n.ds_flex_4,
        n.ds_flex_5,
        CAST(n.last_updated_datetime AS TIMESTAMP_TZ(9)) AS last_updated_datetime,
        1 AS customer_sorting_order,
        CAST(NULL AS VARCHAR) AS bm_cust_nbr,
        CAST(n.last_updated_datetime AS TIMESTAMP_TZ(9)) AS rowcreated
    FROM {{ ref('int_cdp__mw_customer_null_transaction') }} AS n
),

all_customers AS (
    SELECT * FROM branch_unified
    UNION ALL
    SELECT * FROM branch_contact
    UNION ALL
    SELECT * FROM branch_transaction
    UNION ALL
    SELECT * FROM branch_null_transaction
),

customer_min_row_created AS (
    SELECT
        source_customer_id,
        MIN(rowcreated) AS rowcreated
    FROM all_customers
    GROUP BY source_customer_id
),

deduped_customers AS (
    SELECT *
    FROM all_customers
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY source_customer_id
        ORDER BY last_updated_datetime DESC NULLS LAST,
                 customer_sorting_order DESC
    ) = 1
)

SELECT
    d.* EXCLUDE (rowcreated),
    m.rowcreated
FROM deduped_customers AS d
LEFT JOIN customer_min_row_created AS m
    ON d.source_customer_id = m.source_customer_id
