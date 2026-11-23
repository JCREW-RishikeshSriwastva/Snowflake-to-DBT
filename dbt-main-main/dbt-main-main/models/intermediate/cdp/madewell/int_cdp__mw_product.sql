{{
    config(
        materialized='table',
        unique_key='product_id',
        tags=['cdp_product','cdp']
    )
}}
WITH
product_raw AS (
    SELECT * FROM {{ ref('stg_cdp__mw_product') }}
),

product_transaction AS (
    SELECT * FROM {{ ref('int_cdp__mw_transaction_item') }}
),

product_transaction_aggregate AS (
    SELECT
        product_id,
        MIN(transaction_date) AS first_transaction_date,
        MAX(transaction_date) AS last_transaction_date,
        COUNT(transaction_item_id) AS total_transaction_count,
        COUNT(CASE
            WHEN transaction_date >= DATEADD('DAY', -30, CURRENT_DATE)
                AND transaction_date < CURRENT_DATE
                THEN transaction_item_id
        END) AS total_transaction_count_last_30_days,
        COUNT(CASE
            WHEN transaction_date >= DATEADD('MONTH', -12, CURRENT_DATE)
                AND transaction_date <= CURRENT_DATE
                THEN transaction_item_id
        END) AS total_transaction_count_last_12_months,

        COUNT(CASE
            WHEN transaction_date >= DATEADD('MONTH', -24, CURRENT_DATE)
                AND transaction_date < DATEADD('MONTH', -12, CURRENT_DATE)
                THEN transaction_item_id
        END) AS total_transaction_count_last_13_24_months,
        SUM(sales_revenue) AS total_revenue,
        SUM(CASE
            WHEN transaction_date >= DATEADD('MONTH', -12, CURRENT_DATE)
                AND transaction_date <= CURRENT_DATE
                THEN sales_revenue
            ELSE 0
        END) AS total_revenue_last_12_months,
        SUM(CASE
            WHEN transaction_date >= DATEADD('MONTH', -24, CURRENT_DATE)
                AND transaction_date < DATEADD('MONTH', -12, CURRENT_DATE)
                THEN sales_revenue
            ELSE 0
        END) AS total_revenue_last_13_24_months,
        SUM(quantity) AS quantity_sold,
        SUM(CASE
            WHEN transaction_date >= DATEADD('MONTH', -12, CURRENT_DATE)
                AND transaction_date <= CURRENT_DATE
                THEN quantity
            ELSE 0
        END) AS quantity_sold_last_12_months,
        SUM(CASE
            WHEN transaction_date >= DATEADD('MONTH', -24, CURRENT_DATE)
                AND transaction_date < DATEADD('MONTH', -12, CURRENT_DATE)
                THEN quantity
            ELSE 0
        END) AS quantity_sold_last_13_24_months
    FROM
        product_transaction
    GROUP BY ALL
)

SELECT
    p.*,
    pa.first_transaction_date,
    pa.last_transaction_date,
    pa.total_transaction_count,
    pa.total_transaction_count_last_30_days,
    pa.total_transaction_count_last_12_months,
    pa.total_transaction_count_last_13_24_months,
    pa.total_revenue,
    pa.total_revenue_last_12_months,
    pa.total_revenue_last_13_24_months,
    pa.quantity_sold,
    pa.quantity_sold_last_12_months,
    pa.quantity_sold_last_13_24_months,
    CASE
        WHEN UPPER(p.brand) = 'FACTORY' THEN 'FA'
        WHEN UPPER(p.brand) = 'JCREW' THEN 'JC'
        WHEN UPPER(p.brand) = 'MADEWELL' THEN 'MW'
    END AS brand_code
FROM
    product_raw AS p
LEFT JOIN
    product_transaction_aggregate AS pa
    ON p.product_id = pa.product_id