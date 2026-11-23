WITH source AS (

    SELECT
        {{ dbt_utils.star(from=source('sap', 't618t_v')) }}
    FROM {{ source('sap', 't618t_v') }}

),

renamed AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['mandt', 'spras', 'land1', 'expvz']) }} AS pk,
        mandt AS client_id,
        spras AS language_key,
        land1 AS country_code,
        expvz AS item_shipping_method,
        bezei AS mode_of_transport_description,
        glchangetime AS last_synced_at,
        {{ is_deleted_flag() }}
    FROM source

)

SELECT * FROM renamed
