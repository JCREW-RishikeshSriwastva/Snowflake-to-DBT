{{ 
    config(
        enabled = False,
        materialized = 'incremental',
        unique_key='pk',
        incremental_strategy = 'merge',
        on_schema_change= 'sync_all_columns',
        full_refresh=False
    ) 
}}
 -- could use append strategy here but there aren't enough benefits to justify losing the flexibility of a merge
 -- Compute isn't a concern here and merge allows us to update same day without manual CRUD ops
WITH ord_order_line AS (
    SELECT
        order_pk,
        order_id,
        order_line_id,
        line_max_fulfillment_status_id,
        fulfillment_bucket,
    FROM {{ ref('stg_mao__ord_order_line') }}
),

ord_order AS (
    SELECT
        order_pk,
        order_type_id
    FROM {{ ref('stg_mao__ord_order') }}
),

ful_fulfillment AS (
    SELECT
        fulfillment_pk,
        fulfillment_id,
        total_shorts_quantity,
        ship_from_store_number AS short_location
    FROM {{ ref('stg_mao__ful_fulfillment') }}
),

ful_fulfillment_line AS (
    SELECT
        order_id,
        order_line_id,
        fulfillment_pk,
        release_id,
        fulfillment_line_pk
    FROM {{ ref('stg_mao__ful_fulfillment_line') }}
),

shorts AS (
    SELECT
        fulfillment_line_pk,
        shorted_date,
    FROM {{ ref('stg_mao__ful_fulfillment_line_shorts') }}
),

historical AS (
    SELECT
        {{ dbt_utils.star(from=ref('stg_edwprd__store_rejected_units')) }}
    FROM {{ ref('stg_edwprd__store_rejected_units')}}
),

final AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['shorted_date', 'short_location', 'fulfillment_bucket']) }} AS pk, 
        shorted_date,
        short_location,
        fulfillment_bucket,
        CURRENT_TIMESTAMP AS last_updated,
        COUNT(ful_fulfillment_line.release_id) AS reject_count
    FROM ord_order_line
    INNER JOIN ord_order
        ON ord_order_line.order_pk = ord_order.order_pk
    INNER JOIN ful_fulfillment_line
        ON ord_order_line.order_id = ful_fulfillment_line.order_id
            AND ord_order_line.order_line_id = ful_fulfillment_line.order_line_id
    INNER JOIN ful_fulfillment
        ON ful_fulfillment_line.fulfillment_pk = ful_fulfillment.fulfillment_pk
            AND ful_fulfillment_line.release_id = ful_fulfillment.fulfillment_id
    INNER JOIN shorts
        ON ful_fulfillment_line.fulfillment_line_pk = shorts.fulfillment_line_pk
    WHERE ful_fulfillment.total_shorts_quantity != 0
        AND ord_order_line.line_max_fulfillment_status_id NOT IN ('18000','19000','8500','8000','11000') -- numbers represent all pending and completed returns
        AND ord_order.order_type_id IN (
            'CallCenter Order','EGC Promo','EMPLOYEE','EOP','eShopWorld','NORDSTROM',
            'Single Swipe','ThredUp','US-ECOM','US-WEB','QC','Ship No Bill','Bill_No_Ship'
          )
        AND shorted_date = CURRENT_DATE - 1 -- the append only logic

    GROUP BY
        shorted_date,
        short_location,
        fulfillment_bucket,
        pk
)

{% if not is_incremental() %}

    SELECT 
        pk,
        shorted_date,
        short_location,
        fulfillment_bucket,
        reject_count,
        last_updated
    FROM historical

{% else %}
    SELECT 
        pk,
        shorted_date,
        short_location,
        fulfillment_bucket,
        reject_count,
        last_updated
    FROM final
{% endif %}    
