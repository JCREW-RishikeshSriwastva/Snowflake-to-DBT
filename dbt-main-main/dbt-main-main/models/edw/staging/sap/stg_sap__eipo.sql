WITH

source AS (

    SELECT
        {{ dbt_utils.star(from = source('sap','eipo_v')) }}
    FROM {{ source('sap', 'eipo_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['exnum','expos']) }} AS pk,
        expos AS foreign_trade_item_number,
        exnum AS foreign_trade_number,
        stawn AS commodity_code,
        herkl AS material_origin_country,
        {{ is_deleted_flag() }},
        glchangetime AS last_synced_at,

    FROM source

)

SELECT * FROM renamed