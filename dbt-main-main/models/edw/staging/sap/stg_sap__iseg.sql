WITH source AS (
    SELECT * FROM {{ source('sap', 'iseg_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['iblnr', 'mandt', 'gjahr', 'zeili']) }} AS pk,
        mandt AS client_id,
        iblnr AS physical_inventory_document_id,
        TRY_CAST(gjahr AS INTEGER) AS physical_inventory_document_year,
        zeili AS physical_inventory_line_item_id,
        zldat AS count_date,
        werks AS store_number,
        matnr AS material_id,
        lgort AS storage_location,
        meins AS base_uom,
        buchm AS book_quantity,
        erfmg AS counted_quantity,
        buchw AS book_value_at_retail,
        wrtbm AS book_value_at_cost,
        wrtzl AS count_value_at_cost,
        vkwra AS value_at_sales_prices_excluding_vat,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
