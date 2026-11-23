{{
    config(
        materialized='view'
    )
}}

{#
    Control report: compares legacy T_SALES_PAYMENT (BW-loaded) against the new fact_retail_sales_receipts (dbt-reconstructed).

    The legacy table uses CURTYPE rows ('10' = local currency for non-USD, '20' = USD/converted).
    The new model stores measures in document currency only (USD conversion owned by BI semantic layer).

    Comparison approach:
      - Legacy CURTYPE='20' measures → new model measures filtered to document_currency='USD'
      - This covers ~99% of rows (all US stores). Non-USD stores (Canada/HK) excluded from this control.

    Only compares dates present in BOTH tables to avoid false positives from data freshness lag.
    Any rows returned indicate real discrepancies between legacy and new.
#}

-- Legacy: aggregate CURTYPE='20' (USD/reporting currency) rows by PLANT + CALDAY
WITH legacy_usd AS (

    SELECT
        plant,
        calday,
        COUNT(*)                                  AS row_count,
        SUM(CAST(rt_salspet AS NUMBER(18,2)))     AS total_net_sales_excl_tax,
        SUM(CAST(rt_salspit AS NUMBER(18,2)))     AS total_net_sales_incl_tax,
        SUM(CAST(rt_salslpu AS NUMBER(18,2)))     AS total_sales_cost,
        SUM(CAST(rt_meanpay AS NUMBER(20,5)))     AS total_tender_amount,
        SUM(CAST(rt_commis AS NUMBER(18,2)))      AS total_commission,
        SUM(CAST(rt_pricdif AS NUMBER(18,2)))     AS total_price_difference,
        SUM(CAST(rt_pricred AS NUMBER(18,2)))     AS total_price_reduction,
        SUM(CAST(rt_salreba AS NUMBER(18,2)))     AS total_base_qty,
        SUM(CAST(rt_salresa AS NUMBER(18,2)))     AS total_sales_qty,
        SUM(CAST(rt_nosalre AS NUMBER(18,2)))     AS total_transactions
    FROM {{ source('edw', 'T_SALES_PAYMENT') }}
    WHERE calday >= TO_CHAR(DATEADD('day', -7, CURRENT_DATE()), 'YYYYMMDD')
      AND curtype = '20'
    GROUP BY plant, calday

),

-- New model: aggregate measures for USD-domestic rows by store_number + posting_date
new_model_usd AS (

    SELECT
        store_number                              AS plant,
        TO_CHAR(posting_date, 'YYYYMMDD')         AS calday,
        COUNT(*)                                  AS row_count,
        SUM(net_sales_excluding_tax)              AS total_net_sales_excl_tax,
        SUM(net_sales_including_tax)              AS total_net_sales_incl_tax,
        SUM(sales_cost)                           AS total_sales_cost,
        SUM(tender)                               AS total_tender_amount,
        SUM(commission)                           AS total_commission,
        SUM(price_difference)                     AS total_price_difference,
        SUM(price_reduction)                      AS total_price_reduction,
        SUM(sales_base_quantity)                  AS total_base_qty,
        SUM(sales_quantity)                       AS total_sales_qty,
        SUM(transaction_count)                    AS total_transactions
    FROM {{ ref('fact_retail_sales_receipts') }}
    WHERE posting_date >= DATEADD('day', -7, CURRENT_DATE())
      AND document_currency = 'USD'
    GROUP BY store_number, posting_date

),

-- Restrict to dates present in both tables
common_dates AS (

    SELECT DISTINCT calday FROM legacy_usd
    INTERSECT
    SELECT DISTINCT calday FROM new_model_usd

),

legacy AS (

    SELECT * FROM legacy_usd
    WHERE calday IN (SELECT calday FROM common_dates)

),

new_model AS (

    SELECT * FROM new_model_usd
    WHERE calday IN (SELECT calday FROM common_dates)

)

SELECT
    COALESCE(l.plant, n.plant)              AS plant,
    COALESCE(l.calday, n.calday)            AS calday,

    -- Row counts
    l.row_count                             AS legacy_row_count,
    n.row_count                             AS new_row_count,

    -- Net sales excluding tax
    l.total_net_sales_excl_tax              AS legacy_net_sales_excl_tax,
    n.total_net_sales_excl_tax              AS new_net_sales_excl_tax,
    ROUND((n.total_net_sales_excl_tax - l.total_net_sales_excl_tax)
        / NULLIF(l.total_net_sales_excl_tax, 0) * 100, 2) AS pct_diff_net_sales_excl_tax,

    -- Net sales including tax
    l.total_net_sales_incl_tax              AS legacy_net_sales_incl_tax,
    n.total_net_sales_incl_tax              AS new_net_sales_incl_tax,
    ROUND((n.total_net_sales_incl_tax - l.total_net_sales_incl_tax)
        / NULLIF(l.total_net_sales_incl_tax, 0) * 100, 2) AS pct_diff_net_sales_incl_tax,

    -- Sales cost
    l.total_sales_cost                      AS legacy_sales_cost,
    n.total_sales_cost                      AS new_sales_cost,
    ROUND((n.total_sales_cost - l.total_sales_cost)
        / NULLIF(l.total_sales_cost, 0) * 100, 2) AS pct_diff_sales_cost,

    -- Tender amount
    l.total_tender_amount                   AS legacy_tender_amount,
    n.total_tender_amount                   AS new_tender_amount,
    ROUND((n.total_tender_amount - l.total_tender_amount)
        / NULLIF(l.total_tender_amount, 0) * 100, 2) AS pct_diff_tender_amount,

    -- Commission
    l.total_commission                      AS legacy_commission,
    n.total_commission                      AS new_commission,
    ROUND((n.total_commission - l.total_commission)
        / NULLIF(l.total_commission, 0) * 100, 2) AS pct_diff_commission,

    -- Price difference
    l.total_price_difference                AS legacy_price_difference,
    n.total_price_difference                AS new_price_difference,
    ROUND((n.total_price_difference - l.total_price_difference)
        / NULLIF(l.total_price_difference, 0) * 100, 2) AS pct_diff_price_difference,

    -- Price reduction
    l.total_price_reduction                 AS legacy_price_reduction,
    n.total_price_reduction                 AS new_price_reduction,
    ROUND((n.total_price_reduction - l.total_price_reduction)
        / NULLIF(l.total_price_reduction, 0) * 100, 2) AS pct_diff_price_reduction,

    -- Base quantity
    l.total_base_qty                        AS legacy_base_qty,
    n.total_base_qty                        AS new_base_qty,

    -- Sales quantity
    l.total_sales_qty                       AS legacy_sales_qty,
    n.total_sales_qty                       AS new_sales_qty,

    -- Transactions
    l.total_transactions                    AS legacy_transactions,
    n.total_transactions                    AS new_transactions

FROM legacy AS l
FULL OUTER JOIN new_model AS n
    ON l.plant = n.plant
    AND l.calday = n.calday
WHERE l.row_count != n.row_count
    OR ABS(COALESCE(l.total_net_sales_excl_tax, 0) - COALESCE(n.total_net_sales_excl_tax, 0)) > 0.01
    OR ABS(COALESCE(l.total_net_sales_incl_tax, 0) - COALESCE(n.total_net_sales_incl_tax, 0)) > 0.01
    OR ABS(COALESCE(l.total_sales_cost, 0) - COALESCE(n.total_sales_cost, 0)) > 0.01
    OR ABS(COALESCE(l.total_tender_amount, 0) - COALESCE(n.total_tender_amount, 0)) > 0.01
    OR ABS(COALESCE(l.total_commission, 0) - COALESCE(n.total_commission, 0)) > 0.01
    OR ABS(COALESCE(l.total_price_difference, 0) - COALESCE(n.total_price_difference, 0)) > 0.01
    OR ABS(COALESCE(l.total_price_reduction, 0) - COALESCE(n.total_price_reduction, 0)) > 0.01
    OR ABS(COALESCE(l.total_base_qty, 0) - COALESCE(n.total_base_qty, 0)) > 0.01
    OR ABS(COALESCE(l.total_sales_qty, 0) - COALESCE(n.total_sales_qty, 0)) > 0.01
    OR ABS(COALESCE(l.total_transactions, 0) - COALESCE(n.total_transactions, 0)) > 0.01
    OR l.plant IS NULL
    OR n.plant IS NULL
