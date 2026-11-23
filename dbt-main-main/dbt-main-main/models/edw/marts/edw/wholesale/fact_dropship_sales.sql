/*
Purpose: Drop ship sales fact table with orderline and status level details for orderline's lifecycle.
Source: stg_mif__bw_nds_po_lvl_vw
Grain: One row per order_line_pk + order_status.
Note: All order statuses are retained so the same order_line_pk can appear as Released (R) and Shipped (S).
      Reporting metrics DROP SHIP U SLS and DROP SHIP $ SLS must filter to order_status = 'S'.
      Staging holds the same lifecycle grain if a status-filtered mart is not needed downstream.
*/

WITH sales_staging AS (
    SELECT
        {{ dbt_utils.star(from=ref('stg_mif__bw_nds_po_lvl_vw')) }}
    FROM {{ ref('stg_mif__bw_nds_po_lvl_vw') }}
),

dim_product AS (
    SELECT
        product_key,
        material_id
    FROM {{ ref('dim_product') }}
),

dim_store AS (
    SELECT
        location_key,
        store_number
    FROM {{ ref('store') }}
)

SELECT
    -- Surrogate key (fact primary key)
    {{ dbt_utils.generate_surrogate_key(['s.order_line_pk', 's.order_status']) }} AS dropship_sales_key,

    -- Dimension foreign keys (surrogate keys)
    dp.product_key,
    ds.location_key,

    -- Grain / natural keys
    s.order_id,
    s.order_line_pk,
    s.dropship_purchase_order_number,
    s.material_id,
    s.order_status,
    s.order_type,
    s.distribution_channel,
    s.store_number,
    s.dropship_order_date,

    -- Measures (all statuses; filter to order_status = 'S' for shipped sales reporting)
    s.units AS dropship_sales_units,
    s.amount AS dropship_sales_amount,

    -- Audit
    s.last_synced_at

FROM sales_staging s
LEFT JOIN dim_product dp
    ON s.material_id = dp.material_id
LEFT JOIN dim_store ds
    ON s.store_number = ds.store_number
