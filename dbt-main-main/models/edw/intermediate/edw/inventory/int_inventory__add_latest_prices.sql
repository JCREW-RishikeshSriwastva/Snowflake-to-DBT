{{
  config(
    materialized = "view"
  )
}}

WITH int_pricing__extend_original_prices AS (
    SELECT
        material_id,
        valid_to,
        valid_from,
        amount
    FROM 
        {{ ref('int_pricing__extend_original_prices') }}
    WHERE
        condition_type = 'ZOPR'  -- original price
        AND last_synced_at < CURRENT_DATE()  -- to match old inventory tables, we cut off pricing updates at midnight
),

inventory_attributes AS (
    SELECT
        {{ dbt_utils.star(from=ref('int_inventory__add_pricing_attributes'), relation_alias='inv') }},
        LAST_VALUE(
            COALESCE(eop.amount, inv.original_retail_price)
        ) 
        OVER (
            PARTITION BY inv.material_id, inv.store_number 
            ORDER BY inv.document_posting_date
        ) as latest_original_retail_price,
        LAST_VALUE(inv.ticket_price)
            OVER (
                PARTITION BY inv.material_id, inv.store_number
                ORDER BY inv.document_posting_date
            ) AS latest_ticket_price
    FROM
        {{ ref('int_inventory__add_pricing_attributes') }} AS inv
    LEFT JOIN int_pricing__extend_original_prices AS eop
        ON inv.generic_material_id = eop.material_id
            AND inv.document_posting_date BETWEEN eop.valid_from AND eop.valid_to
)

SELECT
    {{ dbt_utils.star(from=ref('int_inventory__add_pricing_attributes')) }},
    latest_original_retail_price,
    latest_ticket_price
FROM
    inventory_attributes
