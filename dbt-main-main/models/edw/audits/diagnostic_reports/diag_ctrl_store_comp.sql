{{
    config(
        materialized='view',
        enabled=false
    )
}}

/*
    Diagnostic companion to ctrl_store_comp.

    Usage in the dbt Cloud IDE:
      Preview as-is → Report 4: high-level summary (Matches / Mismatches / In old not new / Not in old in new)

      Swap the final SELECT to one of the lines below for other reports:

        select * from diag_per_pk
            Report 1 — one row per failing pk; status label + mismatch_detail object

        select * from diag_per_column
            Report 2 — one row per column; count_pk_mismatches and count_is_only_mismatch

        select * from diag_column_detail where column_name = '<col>'
            Report 3 — old_state_value vs. new_state_value for a specific column

    When diagnosing a production failure, enable dbt Cloud defer so that ref() resolves
    to production artifacts if upstream models have not been built in your dev schema.
*/

{% set old_store_comp %}
WITH store_comp AS (
    SELECT
        TRY_TO_DATE(CALDAY, 'YYYYMMDD') AS DATE_DAY,
        LPAD(ZCMP_PLNT, 4, '0') AS STORE_NO,
        DECODE(ZCOMPS_CD, 'C', 1, 0) AS IS_COMP_FLAG
    FROM EDW.ANALYTICS.T_STORE_COMP
    WHERE TRY_TO_NUMBER(ZCMP_PLNT) IS NOT NULL
      --AND ZCMP_PLNT NOT IN ('993', '994', '995')
      AND DATE_DAY > '2018-10-14'
),
store AS (
    SELECT
        TRY_TO_NUMBER(PLANT) AS PLANT,
        MAX(ZSD_OPND) AS ZSD_OPND,
        MAX(ZSD_CLOSE) AS ZSD_CLOSE
    FROM EDW.ANALYTICS.T_STORE
    WHERE TRY_TO_NUMBER(PLANT) IS NOT NULL
    GROUP BY PLANT
),
joined AS (
    SELECT
        a.*,
        s.ZSD_OPND,
        s.ZSD_CLOSE,
        REGEXP_LIKE(STORE_NO, '[0-9]+') AS IS_STORE,
        CASE
            WHEN s.ZSD_OPND <= TO_CHAR(CONVERT_TIMEZONE('America/New_York', CURRENT_TIMESTAMP), 'YYYYMMDD')
                 AND s.ZSD_OPND <> 0 THEN 0
            ELSE 1
        END AS IS_FUTURE_STORE,
        CASE
            WHEN s.ZSD_CLOSE = 0 THEN 0
            WHEN s.ZSD_CLOSE <= TO_CHAR(CURRENT_DATE, 'YYYYMMDD') THEN 1
            ELSE 0
        END AS IS_CLOSED_STORE
    FROM store_comp a
    JOIN store s
      ON TRY_TO_NUMBER(s.PLANT) = TRY_TO_NUMBER(a.STORE_NO)
)
SELECT
    DATE_DAY AS DATE,
    DECODE(IS_COMP_FLAG, '1', 'COMP', '0', 'NON-COMP') AS COMP_FLAG,
    COUNT(STORE_NO) AS TOTAL_STORES
FROM joined
WHERE IS_CLOSED_STORE = 0
  AND IS_FUTURE_STORE = 0
GROUP BY 1, 2
{% endset %}

{% set new_store_comp %}
WITH store_comp AS (
    SELECT
        DATE_DAY,
        STORE_NUMBER,
        DECODE(IS_COMP_FLAG, TRUE, 1, 0) AS IS_COMP_FLAG
    FROM {{ ref('store_comp') }}
    WHERE TRY_TO_NUMBER(STORE_NUMBER) IS NOT NULL
      AND DATE_DAY > '2018-10-14'
      --AND STORE_NUMBER NOT IN ('993', '994', '995')
),
store AS (
    SELECT 
        TRY_TO_NUMBER(PLANT) AS PLANT,
        MAX(ZSD_OPND) AS ZSD_OPND,
        MAX(ZSD_CLOSE) AS ZSD_CLOSE
    FROM EDW.ANALYTICS.T_STORE
    WHERE TRY_TO_NUMBER(PLANT) IS NOT NULL
    GROUP BY PLANT
),
joined AS (
    SELECT 
        v.*,
        s.ZSD_OPND,
        s.ZSD_CLOSE,
        CASE 
            WHEN s.ZSD_OPND <= TO_CHAR(CONVERT_TIMEZONE('America/New_York', CURRENT_TIMESTAMP), 'YYYYMMDD')
                 AND s.ZSD_OPND <> 0 THEN 0 
            ELSE 1 
        END AS IS_FUTURE_STORE,
        CASE 
            WHEN s.ZSD_CLOSE = 0 THEN 0
            WHEN s.ZSD_CLOSE <= TO_CHAR(CURRENT_DATE, 'YYYYMMDD') THEN 1 
            ELSE 0 
        END AS IS_CLOSED_STORE
    FROM store_comp v
    JOIN store s
      ON TRY_TO_NUMBER(s.PLANT) = TRY_TO_NUMBER(v.STORE_NUMBER)
)
SELECT 
    DATE_DAY AS DATE,
    DECODE(IS_COMP_FLAG, 1, 'COMP', 0, 'NON-COMP') AS COMP_FLAG,
    COUNT(STORE_NUMBER) AS TOTAL_STORES
FROM joined
WHERE IS_CLOSED_STORE = 0 
  AND IS_FUTURE_STORE = 0
GROUP BY 1, 2
{% endset %}

{{
    ctrl_diagnostics(
        a_query     = old_store_comp,
        b_query     = new_store_comp,
        primary_key = ['DATE', 'COMP_FLAG'],
        columns     = ['total_stores']
    )
}}
