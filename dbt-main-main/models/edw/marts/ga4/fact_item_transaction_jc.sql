WITH transaction_data AS (
    SELECT
        --to ignore the data issue of multiple trans_id against sfcc_id and pick latest
        max(transaction_id) AS transaction_id, 
        source_transaction_number_alternative as sfcc_transaction_id,
        t.product_id,
        transaction_subtype,
        sum(t.quantity_purchased) as quantity, --sum quantities to cover cases of same product bought in multiple quantities
        sum(t.sale_revenue) as revenue,
        max(t.full_price_promo_markdown_flag) as markdown_status,
        max(t.backorder_indicator = 1) as is_backorder,
        sum(t.initial_ticket_price) AS original_price,
        sum(t.cost_basis) as unit_cost 

    FROM {{ ref('transaction_summary__jc') }} t
    WHERE store_number = 'LBDI' --JC ecomm
    AND date(transaction_date) >= '2024-07-01' -- Just temp pulling 90days of prior data from GA cutoff 10/1/24
    --AND transaction_subtype NOT IN ('Demand') --demand is a transitional status
    GROUP BY ALL
),

purchase_events AS (
    SELECT
        item_key,
        event_key,
        session_key,
        COALESCE(variant_code, style_id, NULL) as material_id,
        style_id,
        transaction_id as sfcc_transaction_id,
        event_date
    FROM {{ ref('int_ga4__unpack_item_events_jc') }}
    WHERE is_purchase = TRUE
    {{ ga4_ci_lookback('event_date') }}
),

transactions_with_markdown_buckets AS (
    SELECT
        *,
        CASE 
        WHEN markdown_status IN ('F', 'P') THEN 'REG'
        WHEN markdown_status IN('M') THEN 'MD'
        ELSE NULL
        END AS markdown_bucket
             
    FROM transaction_data
),


combined AS (
    select
        ga4.item_key,
        ga4.sfcc_transaction_id,
        cdp.transaction_id,
        cdp.transaction_subtype,
        ga4.event_key,
        ga4.session_key,
        ga4.material_id,
        ga4.style_id,
        ga4.event_date,
        cdp.quantity,
        cdp.revenue,
        cdp.unit_cost,
        cdp.original_price,
        cdp.markdown_status,
        cdp.markdown_bucket,
        cdp.is_backorder,
        --cdp.transaction_subtype = 'Returned' AS is_return, 
        --cdp.transaction_subtype = 'Canceled' AS is_cancel, 
        case when cdp.sfcc_transaction_id is null then TRUE else FALSE
        end as is_missing_in_cdp,
        CURRENT_TIMESTAMP as updated_at
    FROM purchase_events ga4
    LEFT JOIN transactions_with_markdown_buckets cdp
        ON ltrim(ga4.sfcc_transaction_id,'0') = ltrim(cdp.sfcc_transaction_id, '0')
            AND ltrim(ga4.material_id,'0') = ltrim(cdp.product_id,'0')
    where ga4.sfcc_transaction_id is not null
)

SELECT * FROM combined