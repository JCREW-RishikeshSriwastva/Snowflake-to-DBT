WITH source AS (
    SELECT * FROM {{ source('sap', 'tmca_v') }}
),

renamed_columns AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'bwart', 'sobkz', 'kzbew']) }} AS pk,
        mandt AS client_id,
        bwart AS movement_type,
        sobkz AS special_stock_indicator,
        kzbew AS movement_indicator,
        {{ general_indicator_flag('umlkz') }} AS is_stock_transfer,
        {{ general_indicator_flag('retkz') }} AS is_return,
        {{ general_indicator_flag('invkz') }} AS is_physical_inventory,
        {{ general_indicator_flag('korr') }} AS is_inventory_correction,
        {{ is_deleted_flag() }}
    FROM source
)

SELECT * FROM renamed_columns
